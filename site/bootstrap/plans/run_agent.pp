# Run the puppet agent once; fails on resource or catalog failures
#
# @param target node to run on
plan bootstrap::run_agent (
  Target $target,
) {
  $start  = Integer(Timestamp().strftime('%s'))
  $agent  = '/opt/puppetlabs/bin/puppet agent -t; rc=$?; [ $rc -eq 0 ] || [ $rc -eq 2 ]'
  $result = run_command($agent, $target, '_catch_errors' => true).first

  if $result.ok {
    return undef
  }
  if $result.error.kind == 'puppetlabs.tasks/command-error' {
    fail_plan($result.error)
  }

  # A choria-server restart during the run drops the job status; judge by the run summary instead.
  wait_until_available($target, 'wait_time' => 120)
  $summary = '/opt/puppetlabs/puppet/public/last_run_summary.yaml'
  $check   = [
    "s = YAML.load_file('${summary}')",
    "ok = s.dig('time', 'last_run').to_i >= ${start} && s.dig('resources', 'failed').to_i.zero? && !s.dig('version', 'config').nil?",
    'exit(ok ? 0 : 1)',
  ].join('; ')
  run_command("/opt/puppetlabs/puppet/bin/ruby -ryaml -e \"${check}\"", $target)
}
