require 'xcodeproj'
project_path = '/Users/apple/Documents/HR-Bot/src/HRBot/HRBot.xcodeproj'
project = Xcodeproj::Project.open(project_path)

# Add EnvironmentConfig.swift to main target
main_target = project.targets.find { |t| t.name == 'HRBot' }
core_group = project.main_group.find_subpath(File.join('HRBot', 'Core'), true)
core_group.set_source_tree('<group>')
core_group.set_path('HRBot/Core')

config_file = core_group.new_file('EnvironmentConfig.swift')
main_target.source_build_phase.add_file_reference(config_file)

# Add Tests to test target
test_target = project.targets.find { |t| t.name == 'HRBotTests' }
tests_group = project.main_group.find_subpath('HRBotTests', true)

test_files = ['OllamaClientTests.swift', 'PIIScrubberTests.swift', 'RACEngineTests.swift']
test_files.each do |file_name|
  file_ref = tests_group.new_file(file_name)
  test_target.source_build_phase.add_file_reference(file_ref)
end

project.save
