from feed.client import Client


def titles(client, account):
    return [row["title"] for row in client.entries(account)]


def headline(client, account, id):
    try:
        return client.entry(account, id)["title"]
    except OSError:
        return "The feed is not reachable"
