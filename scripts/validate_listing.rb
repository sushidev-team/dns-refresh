require 'fastlane'
require 'deliver'
require 'deliver/loader'
require 'json'
root = File.expand_path('..', __dir__)
locales = JSON.parse(File.read(File.join(root, 'build/listing/artwork.json'))).keys.sort
images = Deliver::Loader.load_app_screenshots(File.join(root, 'Marketing/screenshots'), false)
abort "Not all locales have images" unless images.map(&:language).uniq.sort == locales
abort "Invalid Mac image" unless images.all? { |i| i.display_type == Deliver::AppScreenshot::DisplayType::APP_DESKTOP }
abort "Expected two images per locale" unless images.group_by(&:language).values.all? { |set| set.size == 2 }
puts "Fastlane recognized #{images.length} Mac images in #{locales.size} locales"
