# upstreamer's benchmark runs: the harness gives the link between its load generator and the
# proxy a delay and a loss rate with netem, from inside unprivileged network namespaces, and those
# cannot load kernel modules. Deleting this file undoes it on the next switch.
{
  boot.kernelModules = [ "sch_netem" ];
}
