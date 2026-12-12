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
}
