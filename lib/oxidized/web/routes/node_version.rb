module Oxidized
  module API
    module Routes
      # Versions and diffs of a node
      module NodeVersion
        def self.registered(app)
          # display the versions of a node
          # URL: /node/version[.json]?node_full=<GroupName/NodeName>
          app.get '/node/version.?:format?' do
            @data = nil
            @group = nil
            @node = nil
            node_full = params[:node_full].to_s
            if node_full.include? '/'
              node_full = node_full.rpartition("/")
              @group = node_full[0]
              @node = node_full[2]
            else
              @node = node_full
            end
            begin
              @data = stored_versions_of @node, @group
            rescue Oxidized::NodeNotFound
              halt_node_not_found @node
            end
            out :versions
          end

          # show the blob of a version
          app.get '/node/version/view.?:format?' do
            node, @json = route_parse :node
            halt_bad_request 'Missing parameter oid' if params[:oid].to_s.empty?
            @info = {
              node: node,
              group: params[:group] || '',
              oid: params[:oid],
              time: Time.at(params[:epoch].to_i),
              num: params[:num]
            }

            begin
              the_data = with_url_group(@info[:group]) do |group|
                api.stored_config_version node, @info[:oid], group: group
              end
            rescue Oxidized::NodeNotFound
              halt_node_not_found node
            rescue Oxidized::VersionNotFound
              @data = "Version not found: #{@info[:oid]}"
              halt 404, out(:error)
            end
            @data = %w[json text].include?(params[:format]) ? the_data : convert_to_utf8(the_data)
            out :version
          end

          # show diffs between 2 version
          app.get '/node/version/diffs' do
            node, @json = route_parse :node
            halt_bad_request 'Missing parameter oid' if params[:oid].to_s.empty?
            @data = nil
            @info = { node: node,
                      group: params[:group] || '',
                      oid: params[:oid],
                      time: Time.at(params[:epoch].to_i),
                      num: params[:num] }
            group = @info[:group]
            begin
              @versions = stored_versions_of node, group
            rescue Oxidized::NodeNotFound
              halt_node_not_found node
            end
            @base = diff_base_version @versions, @info[:oid], params[:oid2]
            # Without oid2, oxidized diffs against the previous version itself
            diff = if params[:oid2].nil?
                     stored_diff_or_nil node, group, @info[:oid], nil
                   elsif @base
                     stored_diff_or_nil node, group, @info[:oid], @base[:oid]
                   end
            @stat = diff ? diff[:stat] : %w[null null]
            @data = diff && !diff[:patch].to_s.empty? ? diff[:patch] : 'No diff available'
            @diff = diff_view @data
            out :diffs
          end

          # used for diff between 2 distant commit
          app.post '/node/version/diffs' do
            query = url_query(params.slice('node', 'group', 'oid', 'epoch', 'num', 'oid2'))
            redirect url_for("/node/version/diffs?#{query}")
          end
        end
      end
    end
  end
end
