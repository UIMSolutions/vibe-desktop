module uim.servicedesk.application.usecases;

import uim.servicedesk.application.dtos;
import uim.servicedesk.domain.entities : Ticket;
import uim.servicedesk.domain.enumerations;
import uim.servicedesk.domain.exceptions : TicketException;
import uim.servicedesk.ports.repositories : TicketRepository;
import uim.servicedesk.ports.usecases : TicketUseCases;
import std.conv : to;
import std.datetime.systime : SysTime, Clock;

/// Clock as an injectable function to keep the interactor testable.
alias Now = SysTime delegate();

final class TicketInteractor : TicketUseCases {
    private TicketRepository repository;
    private Now now;

    this(TicketRepository repository, Now now = null) {
        this.repository = repository;
        this.now = now is null ? () => Clock.currTime : now;
    }

    TicketView[] list(string statusFilter = null) {
        TicketView[] result;
        foreach (t; repository.all())
            if (!statusFilter.length || cast(string) t.status == statusFilter) result ~= view(t);
        return result;
    }

    TicketView open(OpenTicketRequest request) {
        Priority priority;
        try priority = request.priority.to!Priority;
        catch (Exception) throw new TicketException("error.priority.invalid", ["priority": request.priority]);
        auto ticket = new Ticket(repository.nextNumber(), request.subject, priority, now());
        repository.save(ticket);
        return view(ticket);
    }

    TicketView start(ulong n, string assignee) { return change(n, (t) => t.start(assignee)); }
    TicketView resolve(ulong n, string resolution) { return change(n, (t) => t.resolve(resolution)); }
    TicketView reopen(ulong n) { return change(n, (t) => t.reopen()); }
    TicketView close(ulong n) { return change(n, (t) => t.close()); }

    private TicketView change(ulong number, void delegate(Ticket) operation) {
        auto ticket = repository.find(number);
        if (ticket is null) throw new TicketException("error.ticket.notFound", ["number": number.to!string]);
        operation(ticket);
        repository.save(ticket);
        return view(ticket);
    }

    private TicketView view(const Ticket t) {
        string[] actions;
        final switch (t.status) {
            case TicketStatus.open: actions = ["start"]; break;
            case TicketStatus.inProgress: actions = ["resolve", "reopen"]; break;
            case TicketStatus.resolved: actions = ["close", "reopen"]; break;
            case TicketStatus.closed: break;
        }
        return TicketView(t.number, t.subject, cast(string) t.priority, cast(string) t.status,
            t.assignee, t.resolution, t.createdAt.toISOExtString, t.dueAt.toISOExtString,
            t.isOverdue(now()), actions);
    }
}

unittest {
    import std.exception : assertThrown;
    import uim.servicedesk.persistence.repositories : MemoryTicketRepository;
    import core.time : hours;
    auto clock = Clock.currTime;
    auto core = new TicketInteractor(new MemoryTicketRepository, () => clock);
    auto t = core.open(OpenTicketRequest("VPN does not connect", "high"));
    assert(t.number == 1 && t.actions == ["start"]);
    assertThrown!TicketException(core.open(OpenTicketRequest("Some subject", "urgent")));
    assertThrown!TicketException(core.close(1));
    core.start(1, "Kim");
    clock += 25.hours;
    assert(core.list("inProgress")[0].overdue);
    assert(core.resolve(1, "Certificate renewed").actions == ["close", "reopen"]);
    assert(core.close(1).actions.length == 0);
}
