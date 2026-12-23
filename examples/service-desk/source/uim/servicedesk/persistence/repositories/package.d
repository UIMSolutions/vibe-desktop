module uim.servicedesk.persistence.repositories;

import uim.servicedesk.domain.entities : Ticket;
import uim.servicedesk.ports.repositories : TicketRepository;
import std.algorithm : sort;

/// In-memory adapter (tickets ordered newest first).
final class MemoryTicketRepository : TicketRepository {
    private Ticket[ulong] tickets;
    private ulong sequence;

    Ticket[] all() {
        auto result = tickets.values;
        result.sort!((a, b) => a.number > b.number);
        return result;
    }
    Ticket find(ulong number) { auto t = number in tickets; return t is null ? null : *t; }
    void save(Ticket ticket) { tickets[ticket.number] = ticket; }
    ulong nextNumber() { return ++sequence; }
}
