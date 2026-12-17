#!/usr/bin/env ruby
require "yaml"

path = ARGV.fetch(0)
config = YAML.load_file(path)
packages = config["packages"] || {}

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

removed = packages.keys.select { |name| tdlibkit_reference?(name) || tdlibkit_reference?(packages[name]) }
removed.each { |name| packages.delete(name) }
config.delete("packages") if packages.empty?

(config["targets"] || {}).each do |_target_name, target|
  next unless target.is_a?(Hash) && target["dependencies"].is_a?(Array)

  target["dependencies"] = target["dependencies"].reject do |dependency|
    tdlibkit_reference?(dependency)
  end
end

File.write(path, YAML.dump(config))
puts "Prepared #{path}; removed unsupported TDLibKit references: #{removed.empty? ? "none" : removed.join(", ")}"
