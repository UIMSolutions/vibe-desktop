module uim.servicedesk.ports.repositories;

import uim.servicedesk.domain.entities : Ticket;

/// Driven port for ticket persistence.
interface TicketRepository {
    Ticket[] all();
    Ticket find(ulong number);
    void save(Ticket ticket);
    ulong nextNumber();
}
