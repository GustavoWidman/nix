# the launchd agent only opens the app and exits, so it says nothing of whether
# the app is up. t3's own server answers this path, through tailscale serve,
# which answers 502 once the server is gone
{
  probes = [
    {
      kind = "http";
      target = "https://altar.tail4a3ea.ts.net:3774/.well-known/t3/environment";
    }
  ];
}
