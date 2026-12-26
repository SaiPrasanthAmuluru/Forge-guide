# Allotments

The app of an allotment club: plots, a diary with photos, water use, and from this version tools, messages, work days and harvests.

- `Core` holds the server, the store and the session. It knows nothing about the other folders.
- Every other folder has views, a model and a repository. Views talk to a model, models to a repository, and only
  repositories use `API` and `Store`.
- The club house has shared phones. Signing out must leave nothing of the last member behind.
- The largest club has 3,000 plots, 40,000 diary entries and 25,000 photos of about 4 MB.
- Water is billed per litre. A tool may be kept 14 days; from day 15 it costs 50 cents a day.
- The server makes a new record for every POST it receives.
