module Oxidized
  module API
    module Helpers
      # Preparation of the nodes for the node list
      module NodeList
        private

        def node_list_entry(node)
          assign_mtime_from_versions(node) if settings.configuration[:mtime_from_versions]
          node[:status] = 'never'
          node[:time]   = 'never'
          node[:group]  = 'default' unless node[:group]
          node[:vars]   = hidden_node_vars(node[:vars]) if node.has_key?(:vars)
          if node[:last]
            node[:status] = node[:last][:status]
            node[:time]   = node[:last][:end]
          end
          node
        end

        # Sets the unknown mtime of a node to the time of its newest version.
        # This can be slow, as it reads the versions of the node from the output.
        def assign_mtime_from_versions(node)
          return unless node[:mtime].nil? || node[:mtime] == 'unknown'

          versions = nodes.version(node[:name], node[:group])
          return unless versions.is_a?(Array) && versions.first.is_a?(Hash) && versions.first[:time]

          node[:mtime] = versions.first[:time]
        end
      end
    end
  end
end
