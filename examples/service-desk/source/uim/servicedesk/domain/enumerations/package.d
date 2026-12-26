module uim.servicedesk.domain.enumerations;

enum Priority : string { low = "low", normal = "normal", high = "high", critical = "critical" }

/// Ticket lifecycle: open → inProgress → resolved → closed; resolved → reopened (= open).
enum TicketStatus : string { open = "open", inProgress = "inProgress", resolved = "resolved", closed = "closed" }

/// Allowed transitions (state machine table).
bool canTransition(TicketStatus from, TicketStatus to) {
    final switch (from) {
        case TicketStatus.open: return to == TicketStatus.inProgress;
        case TicketStatus.inProgress: return to == TicketStatus.resolved || to == TicketStatus.open;
        case TicketStatus.resolved: return to == TicketStatus.closed || to == TicketStatus.open;
        case TicketStatus.closed: return false;
    }
}

unittest {
    assert(canTransition(TicketStatus.open, TicketStatus.inProgress));
    assert(!canTransition(TicketStatus.open, TicketStatus.closed));
    assert(!canTransition(TicketStatus.closed, TicketStatus.open));
}
