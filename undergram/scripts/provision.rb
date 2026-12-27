# Idempotent: bundle IDs, app group, capabilities, App Store profiles for Undergram.
# Writes profiles to ~/.config/undergram/profiles. Apple ID session (cached cookie) for the app group.
require 'spaceship'
require 'json'
require 'fileutils'
require 'digest'

TEAM = 'L684KXDTQZ'
BASE = 'ai.wizbook.undergram'
GROUP = "group.#{BASE}"
EXTS = { '' => 'Telegram', '.Share' => 'Share', '.Widget' => 'Widget', '.NotificationService' => 'NotificationService',
         '.NotificationContent' => 'NotificationContent', '.SiriIntents' => 'Intents', '.BroadcastUpload' => 'BroadcastUpload' }
OUT = File.expand_path('~/.config/undergram/profiles')
FileUtils.mkdir_p(OUT)

# Reuse the session `fastlane spaceauth -u <apple id>` saved; never prompt for a password.
client = Spaceship::PortalClient.new
client.user = ENV.fetch('APPLE_ID', 'palexlfg@gmail.com')
client.send(:load_session_from_file) or abort 'no saved Apple ID session: run fastlane spaceauth'
client.send(:fetch_olympus_session)
client.team_id = TEAM
Spaceship::Portal.client = client

group = Spaceship::Portal.app_group.find(GROUP) || Spaceship::Portal.app_group.create!(group_id: GROUP, name: 'Undergram group')
puts "group #{group.group_id}"

# The distribution cert whose key is in the undergram signing keychain (sha1 match): headless-unlockable for launchd.
local = `security find-identity -v -p codesigning ~/Library/Keychains/undergram.keychain-db`.scan(/([0-9A-F]{40}) "iPhone Distribution/).flatten
cert = Spaceship::Portal.certificate.production.all.find { |c| local.include?(Digest::SHA1.hexdigest(c.download_raw).upcase) } or abort 'no distribution cert matching the keychain'
puts "cert #{cert.name} exp #{cert.expires}"

EXTS.each do |suffix, name|
  id = BASE + suffix
  app = Spaceship::Portal.app.find(id) || Spaceship::Portal.app.create!(bundle_id: id, name: "Undergram #{name}".gsub(/[^A-Za-z0-9 ]/, ''))
  app = app.update_service(Spaceship::Portal.app_service.app_group.on)
  app = app.update_service(Spaceship::Portal.app_service.push_notification.on) if suffix == ''
  app.associate_groups([group])
  pname = "Undergram #{name} AppStore"
  prof = Spaceship::Portal.provisioning_profile.app_store.find_by_bundle_id(bundle_id: id).find { |p| p.name == pname }
  if prof
    prof.certificates = [cert]
    prof.update!
  else
    Spaceship::Portal.provisioning_profile.app_store.create!(bundle_id: id, certificate: cert, name: pname)
  end
  prof = Spaceship::Portal.provisioning_profile.app_store.find_by_bundle_id(bundle_id: id).find { |p| p.name == pname }
  File.binwrite("#{OUT}/#{name}.mobileprovision", prof.download)
  puts "ok #{id} -> #{name}.mobileprovision"
end
