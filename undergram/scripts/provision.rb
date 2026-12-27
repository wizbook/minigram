# Idempotent: bundle IDs, app group, capabilities, App Store profiles for Undergram.
# Writes profiles to ~/.config/undergram/profiles. Apple ID session (cached cookie) for the app group.
require 'spaceship'
require 'json'
require 'fileutils'

TEAM = 'L684KXDTQZ'
BASE = 'ai.wizbook.undergram'
GROUP = "group.#{BASE}"
EXTS = { '' => 'Telegram', '.Share' => 'Share', '.Widget' => 'Widget', '.NotificationService' => 'NotificationService',
         '.NotificationContent' => 'NotificationContent', '.SiriIntents' => 'Intents', '.BroadcastUpload' => 'BroadcastUpload' }
OUT = File.expand_path('~/.config/undergram/profiles')
FileUtils.mkdir_p(OUT)

Spaceship::Portal.login(ENV.fetch('APPLE_ID', 'palexlfg@gmail.com'))
Spaceship::Portal.select_team(team_id: TEAM)

group = Spaceship::Portal.app_group.find(GROUP) || Spaceship::Portal.app_group.create!(group_id: GROUP, name: 'Undergram group')
puts "group #{group.group_id}"

cert = Spaceship::Portal.certificate.production.all.max_by(&:expires) or abort 'no distribution cert'
puts "cert #{cert.name} exp #{cert.expires}"

EXTS.each do |suffix, name|
  id = BASE + suffix
  app = Spaceship::Portal.app.find(id) || Spaceship::Portal.app.create!(bundle_id: id, name: "Undergram #{name}".gsub(/[^A-Za-z0-9 ]/, ''))
  app = app.update_service(Spaceship::Portal.app_service.app_group.on)
  app = app.update_service(Spaceship::Portal.app_service.push_notification.on) if suffix == ''
  app.associate_groups([group])
  pname = "Undergram #{name} AppStore"
  prof = Spaceship::Portal.provisioning_profile.app_store.find_by_bundle_id(bundle_id: id).find { |p| p.name == pname }
  prof = prof ? prof.repair! : Spaceship::Portal.provisioning_profile.app_store.create!(bundle_id: id, certificate: cert, name: pname)
  prof = Spaceship::Portal.provisioning_profile.app_store.find_by_bundle_id(bundle_id: id).find { |p| p.name == pname }
  File.binwrite("#{OUT}/#{name}.mobileprovision", prof.download)
  puts "ok #{id} -> #{name}.mobileprovision"
end
