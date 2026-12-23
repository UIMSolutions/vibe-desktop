module uim.servicedesk.ports.usecases;

import uim.servicedesk.application.dtos;

/// Driving port of the service desk core.
interface TicketUseCases {
    TicketView[] list(string statusFilter = null);
    TicketView open(OpenTicketRequest request);
    TicketView start(ulong number, string assignee);
    TicketView resolve(ulong number, string resolution);
    TicketView reopen(ulong number);
    TicketView close(ulong number);
}
