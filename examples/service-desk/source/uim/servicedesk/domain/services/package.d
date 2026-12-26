module uim.servicedesk.domain.services;

import uim.servicedesk.domain.enumerations : Priority;
import core.time : Duration, hours;
import std.datetime.systime : SysTime;

/// Service level agreement: maximum time until resolution per priority.
struct ServiceLevelPolicy {
    static Duration resolutionTime(Priority priority) {
        final switch (priority) {
            case Priority.critical: return 4.hours;
            case Priority.high: return 24.hours;
            case Priority.normal: return 72.hours;
            case Priority.low: return 168.hours;
        }
    }

    static SysTime dueAt(SysTime created, Priority priority) {
        return created + resolutionTime(priority);
    }
}

unittest {
    assert(ServiceLevelPolicy.resolutionTime(Priority.critical) < ServiceLevelPolicy.resolutionTime(Priority.low));
}
