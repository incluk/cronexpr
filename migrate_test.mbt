///|
test "migrate_crontab_to_k8s batch-converts legacy crontab into K8s CronJob YAML" {
  let raw =
    #|# Nightly DB Backup
    #|0 2 * * * /opt/scripts/backup.sh
    #|# Weekly Cleanup
    #|@weekly /opt/scripts/cleanup.sh
    #|invalid line
  let (manifests, warnings) = @cronexpr.migrate_crontab_to_k8s(
    raw, "alpine:3.20",
  )
  assert_eq(manifests.length(), 2)
  assert_eq(warnings.length(), 1)
  assert_true(manifests[0].contains("name: nightly-db-backup"))
  assert_true(manifests[0].contains("schedule: \"0 2 * * *\""))
  assert_true(manifests[1].contains("name: weekly-cleanup"))
  assert_true(manifests[1].contains("schedule: \"0 0 * * 0\""))
}
