module uim.inventory.domain.exceptions;

/// Business rule violation. Carries a translation key plus named parameters
/// so that every presentation adapter can localize the message (en/de).
class DomainException : Exception {
    immutable string messageKey;
    immutable(string[string]) parameters;

    this(string messageKey, string[string] parameters = null,
        string file = __FILE__, size_t line = __LINE__) {
        super(messageKey, file, line);
        this.messageKey = messageKey;
        this.parameters = cast(immutable) parameters.dup;
    }
}

/// Requested aggregate does not exist.
final class NotFoundException : DomainException {
    this(string id, string file = __FILE__, size_t line = __LINE__) {
        super("error.product.notFound", ["id": id], file, line);
    }
}
