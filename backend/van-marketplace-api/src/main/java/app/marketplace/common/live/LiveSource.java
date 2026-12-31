package app.marketplace.common.live;

import java.util.Map;
import java.util.Set;
import java.util.UUID;

/** Something that changes while people look at it, such as the place of a van. */
public interface LiveSource {

    /** Tells the sources apart, such as "booking". */
    String kind();

    /** How each of these is now. One that is missing may not be seen any more, and its viewers are disconnected. */
    Map<UUID, ?> now(Set<UUID> ids);
}
