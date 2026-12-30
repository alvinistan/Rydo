package app.marketplace.routes;

import app.marketplace.locations.Places.Place;

/** How far and how long by road. A map provider becomes a second implementation when its cost and licence are agreed. */
interface RoadDistances {

    record Road(int metres, int seconds, String source) {}

    Road between(Place from, Place to);
}
