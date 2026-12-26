namespace :mise do
  desc "Mint an API key for a user by name, as the iOS app's sign-in would: mise:key[jenner,phone]"
  task :key, %i[name surface] => :environment do |_, args|
    user = User.find_by!(name: args.fetch(:name))
    puts ApiKey.rotate!(user: user, surface: args[:surface].presence || "cli")
  end
end
