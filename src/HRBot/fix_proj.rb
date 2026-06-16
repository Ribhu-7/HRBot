require 'xcodeproj'
project_path = '/Users/apple/Documents/HR-Bot/src/HRBot/HRBot.xcodeproj'
project = Xcodeproj::Project.open(project_path)

# Find and remove ContentView.swift and Item.swift from targets and groups
files_to_remove = ['ContentView.swift', 'Item.swift', 'CustomDocumentManagementView.swift']

project.targets.each do |target|
  target.source_build_phase.files.each do |build_file|
    if build_file.file_ref
      name = build_file.file_ref.name || build_file.file_ref.path
      if files_to_remove.include?(name)
        build_file.remove_from_project
      end
    end
  end
end

project.main_group.recursive_children.each do |item|
  if item.is_a?(Xcodeproj::Project::Object::PBXFileReference)
    name = item.name || item.path
    if files_to_remove.include?(name)
      item.remove_from_project
    end
  end
end

# Remove duplicate IntelligenceCard.swift
project.targets.each do |target|
  seen = {}
  target.source_build_phase.files.to_a.each do |build_file|
    if build_file.file_ref
      name = build_file.file_ref.name || build_file.file_ref.path
      if name == 'IntelligenceCard.swift'
        if seen[name]
          puts "Removing duplicate build file #{name}"
          build_file.remove_from_project
        else
          seen[name] = true
        end
      end
    end
  end
end

project.save
