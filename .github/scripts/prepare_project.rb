#!/usr/bin/env ruby
require "yaml"

path = ARGV.fetch(0)
config = YAML.load_file(path)

def tdlibkit_reference?(value)
  case value
  when String
    value.match?(/td.?lib.?kit/i)
  when Hash
    value.any? { |key, child| tdlibkit_reference?(key.to_s) || tdlibkit_reference?(child) }
  when Array
    value.any? { |child| tdlibkit_reference?(child) }
  else
    false
  end
end

packages = config["packages"] || {}
removed = packages.keys.select { |name| tdlibkit_reference?(name) || tdlibkit_reference?(packages[name]) }
removed.each { |name| packages.delete(name) }
config.delete("packages") if packages.empty?

(config["targets"] || {}).each do |_target_name, target|
  next unless target.is_a?(Hash)

  if target["dependencies"].is_a?(Array)
    target["dependencies"] = target["dependencies"].reject { |dependency| tdlibkit_reference?(dependency) }
  end

  # The starter archive references a plist path that is not present in the archive.
  # Let XcodeGen generate the plist from the declared properties instead.
  if target["info"].is_a?(Hash)
    target["info"].delete("path")
  end
end

config["settings"] ||= {}
config["settings"]["base"] ||= {}
config["settings"]["base"]["GENERATE_INFOPLIST_FILE"] = "YES"
config["settings"]["base"]["ASSETCATALOG_COMPILER_APPICON_NAME"] = "AppIcon"

base = config["settings"]["base"]
base["SWIFT_OBJC_BRIDGING_HEADER"] = "TelegramTools/Bridging-Header.h"
base["HEADER_SEARCH_PATHS"] = "$(SRCROOT)/vendor/include"
base["LD_RUNPATH_SEARCH_PATHS"] = "$(inherited) @executable_path/Frameworks"
(config["targets"] || {}).each_value do |target|
  next unless target.is_a?(Hash)
  target["dependencies"] ||= []
  target["dependencies"] << {"framework" => "vendor/libtdjson.xcframework", "embed" => false}
  target["postBuildScripts"] ||= []
  target["postBuildScripts"] << {
    "name" => "Embed TDLib",
    "basedOnDependencyAnalysis" => false,
    "script" => <<~SH
      set -eu
      DYLIB=$(find "$SRCROOT/vendor/libtdjson.xcframework" -path "*/ios-arm64/*" -name "libtdjson*.dylib" | head -n 1)
      test -n "$DYLIB"
      mkdir -p "$TARGET_BUILD_DIR/$FRAMEWORKS_FOLDER_PATH"
      cp "$DYLIB" "$TARGET_BUILD_DIR/$FRAMEWORKS_FOLDER_PATH/libtdjson.dylib"
    SH
  }
end
File.write(path, YAML.dump(config))
puts "Prepared #{path}; removed unsupported TDLibKit references: #{removed.empty? ? "none" : removed.join(", ")}"
puts "Enabled generated Info.plist because the starter archive does not contain the referenced plist file."
