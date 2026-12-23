module uim.servicedesk.domain.entities;

import uim.servicedesk.domain.enumerations;
import uim.servicedesk.domain.exceptions;
import uim.servicedesk.domain.services : ServiceLevelPolicy;
import std.datetime.systime : SysTime;

/// Aggregate root. Status changes only through the state machine.
final class Ticket {
    immutable ulong number;
    immutable string subject;
    immutable Priority priority;
    immutable SysTime createdAt;
    private TicketStatus status_ = TicketStatus.open;
    private string assignee_;
    private string resolution_;

    this(ulong number, string subject, Priority priority, SysTime createdAt) {
        import std.string : strip;
        auto s = subject.strip;
        if (s.length < 5 || s.length > 120) throw new TicketException("error.subject.length");
        this.number = number;
        this.subject = s;
        this.priority = priority;
        this.createdAt = createdAt;
    }

    TicketStatus status() const { return status_; }
    string assignee() const { return assignee_; }
    string resolution() const { return resolution_; }
    SysTime dueAt() const { return ServiceLevelPolicy.dueAt(createdAt, priority); }
    bool isOverdue(SysTime now) const {
        return (status_ == TicketStatus.open || status_ == TicketStatus.inProgress) && now > dueAt;
    }

    void start(string assignee) {
        import std.string : strip;
        if (!assignee.strip.length) throw new TicketException("error.assignee.missing");
        move(TicketStatus.inProgress);
        assignee_ = assignee.strip;
    }

    void resolve(string resolution) {
        import std.string : strip;
        if (resolution.strip.length < 3) throw new TicketException("error.resolution.missing");
        move(TicketStatus.resolved);
        resolution_ = resolution.strip;
    }

    void reopen() { move(TicketStatus.open); resolution_ = null; }
    void close() { move(TicketStatus.closed); }

    private void move(TicketStatus target) {
        if (!canTransition(status_, target))
            throw new TicketException("error.transition",
                ["from": cast(string) status_, "to": cast(string) target]);
        status_ = target;
    }
}

unittest {
    import std.exception : assertThrown;
    import std.datetime.systime : Clock;
    import core.time : hours;
    auto now = Clock.currTime;
    auto t = new Ticket(1, "Printer offline", Priority.critical, now);
    assertThrown!TicketException(t.close());
    t.start("Alex");
    assert(t.isOverdue(now + 5.hours));
    t.resolve("Replaced cable");
    assert(!t.isOverdue(now + 5.hours));
    t.reopen();
    assert(t.status == TicketStatus.open && t.resolution is null);
}
