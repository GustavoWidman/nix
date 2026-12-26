# a launchd job that serves nothing, so phoebe reads when its last copy worked
{
  heartbeat = {
    metric = "mnemosyne_backup_timestamp_seconds";
    within = 6 * 60 * 60;
  };
}
