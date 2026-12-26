# Rooms

Books meeting rooms in several offices. One server process serves all users.

- Times are stored in UTC. Each office has a time zone, and people read and type local times.
- An office manager may edit any booking in their own office. Everyone else may edit only their own.
- A room is billed per started booking: hours booked times the hourly rate of the room.
- The payment service charges once per idempotency key, however often it is called with it.
- A weekly booking keeps its local time all year.
- People can wait for a taken room. When it becomes free, the first one still waiting gets it. A wait ends
  at its own deadline.
- Lists are paged. Walking through all pages shows every booking once.
