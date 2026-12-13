# upstreamer's benchmark runs: the harness gives the link between its load generator and the
# proxy a delay and a loss rate with netem, under a tbf that splits batched sends into wire-sized
# frames so a loss drops one packet rather than a whole batch. It builds that link inside
# unprivileged network namespaces, and those cannot load kernel modules. Deleting this file undoes
# it on the next switch.
{
  boot.kernelModules = [
    "sch_netem"
    "sch_tbf"
  ];

  # netem releases a delayed link's packets in bursts, every packet whose time has come at once,
  # and each lands in the receiving CPU's input backlog. At the default 1000 packets that backlog
  # overflows from a few thousand requests a second, which a NIC's receive ring would absorb, and
  # the harness discards every run with a dropped packet. The limit is global, not per network
  # namespace, so the unprivileged harness cannot raise it itself.
  boot.kernel.sysctl."net.core.netdev_max_backlog" = 65536;
}
