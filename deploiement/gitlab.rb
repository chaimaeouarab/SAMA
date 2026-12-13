# GitLab avec peu de mémoire. Réglages officiels :
# https://docs.gitlab.com/omnibus/settings/memory_constrained_envs/
# Installé dans /etc/gitlab/gitlab.rb par installer-gitlab-vm.sh.
external_url '@URL_GITLAB@'

# Un seul processus pour le site, au lieu de plusieurs.
puma['worker_processes'] = 0
# Moins de tâches de fond en même temps (20 par défaut).
sidekiq['concurrency'] = 10

# Pas de surveillance interne.
prometheus_monitoring['enable'] = false
prometheus['enable'] = false
alertmanager['enable'] = false
gitlab_exporter['enable'] = false
node_exporter['enable'] = false
postgres_exporter['enable'] = false
redis_exporter['enable'] = false
puma['exporter_enabled'] = false
sidekiq['metrics_enabled'] = false
# Serveur pour Kubernetes : inutile ici.
gitlab_kas['enable'] = false

gitaly['configuration'] = {
  concurrency: [
    { 'rpc' => '/gitaly.SmartHTTPService/PostReceivePack', 'max_per_repo' => 3 },
    { 'rpc' => '/gitaly.SSHService/SSHUploadPack', 'max_per_repo' => 3 },
  ],
}
# La mémoire libérée est rendue tout de suite au système.
gitlab_rails['env'] = { 'MALLOC_CONF' => 'dirty_decay_ms:1000,muzzy_decay_ms:1000' }
gitaly['env'] = {
  'MALLOC_CONF' => 'dirty_decay_ms:1000,muzzy_decay_ms:1000',
  'GITALY_COMMAND_SPAWN_MAX_PARALLEL' => '2',
}
