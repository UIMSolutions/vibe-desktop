module uim.servicedesk.domain.exceptions;

/// Business rule violation with a translation key and named parameters.
class TicketException : Exception {
    immutable string messageKey;
    immutable(string[string]) parameters;
    this(string key, string[string] parameters = null, string file = __FILE__, size_t line = __LINE__) {
        super(key, file, line);
        messageKey = key;
        this.parameters = cast(immutable) parameters.dup;
    }
}
