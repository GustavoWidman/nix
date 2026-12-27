# altar runs many small rust builds on a soldered-in ssd, so kache keeps only what is worth
# restoring
{
  services.kache.settings.cache = {
    # linked programs and test binaries fill most of the store and are rarely restored: an
    # edit anywhere below them changes their key
    cache_executables = false;

    # a restore takes about this long, so it saves nothing on a quicker compile. each stored
    # result is also flushed to disk file by file, which writes far more than its size
    min_store_compile_ms = 150;

    # the size limit counts bytes, so results of a few hundred bytes would pile up under it
    gc_max_age_hours = 7 * 24;
  };
}
