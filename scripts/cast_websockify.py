#!/usr/bin/env python3
"""Launch Websockify with the actual peer IP passed to the auth plugin."""

from urllib.parse import parse_qs, urlparse

from websockify import websocketproxy


def get_target_for_peer(self, target_plugin):
    query = parse_qs(urlparse(self.path).query)
    values = query.get("token", [])
    token = values[0].rstrip("\n") if values else None
    if token is None:
        raise self.server.EClose("Token not present")
    result = target_plugin.lookup(token, self.client_address[0])
    if result is None:
        raise self.server.EClose("Token not found")
    return result


websocketproxy.ProxyRequestHandler.get_target = get_target_for_peer

if __name__ == "__main__":
    websocketproxy.websockify_init()
