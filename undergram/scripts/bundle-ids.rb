# Idempotent: register Undergram bundle IDs + capabilities via the ASC API key (no Apple ID needed).
# The app group itself needs an Apple ID session (provision.rb); the API has no appGroups endpoint.
require 'spaceship'
iss = JSON.parse(File.read(File.expand_path('~/.appstoreconnect/api_key.json')))['issuer_id']
Spaceship::ConnectAPI.token = Spaceship::ConnectAPI::Token.create(key_id: '75W8LM5F94', issuer_id: iss,
  filepath: File.expand_path('~/.appstoreconnect/private_keys/AuthKey_75W8LM5F94.p8'))
BASE = 'ai.wizbook.undergram'
{ '' => 'Undergram', '.Share' => 'Undergram Share', '.Widget' => 'Undergram Widget',
  '.NotificationService' => 'Undergram NotificationService', '.NotificationContent' => 'Undergram NotificationContent',
  '.SiriIntents' => 'Undergram Intents', '.BroadcastUpload' => 'Undergram BroadcastUpload' }.each do |suffix, name|
  id = BASE + suffix
  b = Spaceship::ConnectAPI::BundleId.find(id) ||
      Spaceship::ConnectAPI::BundleId.create(name: name, platform: 'IOS', identifier: id)
  caps = b.get_capabilities.map(&:capability_type)
  want = ['APP_GROUPS'] + (suffix == '' ? ['PUSH_NOTIFICATIONS'] : [])
  (want - caps).each { |c| b.create_capability(c) }
  puts "#{id} caps=#{b.get_capabilities.map(&:capability_type).sort.join(',')}"
end
