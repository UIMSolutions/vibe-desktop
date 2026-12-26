module uim.servicedesk.application.dtos;

struct OpenTicketRequest { string subject; string priority; }

struct TicketView {
    ulong number;
    string subject;
    string priority;
    string status;
    string assignee;
    string resolution;
    string createdAt; // ISO 8601
    string dueAt;     // ISO 8601
    bool overdue;
    string[] actions; // transitions allowed in the current state
}
