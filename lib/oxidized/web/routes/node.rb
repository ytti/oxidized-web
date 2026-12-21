module Oxidized
  module API
    module Routes
      # Fetch, queue and show a single node
      module Node
        def self.registered(app)
          # URL: /node/fetch/<group>/<node>.json
          # Gets the configuration of a node
          # <group> is optional. Without group, the node without group is
          # used, else the node in any group
          # .json is optional. If given, will return the output in json format
          app.get '/node/fetch/?*?/:node' do
            node, @json = route_parse :node
            group = splat_group
            begin
              @data = with_url_group(group) { |g| api.stored_config node, group: g }
            rescue Oxidized::NodeNotFound
              halt_node_not_found node, :text
            rescue Oxidized::ConfigNotFound
              @data = "No configuration stored for #{node}"
              halt 404, out(:text)
            rescue Oxidized::AmbiguousNode => e
              @data = e.message
              halt 400, out(:text)
            rescue Oxidized::NotSupported => e
              @data = e.message
              halt 501, out(:text)
            end
            out :text
          end

          # URL: /node/next/<group>/<node>[.json]
          # <group> is optional. Without group, the node without group is
          # queued, else the node in every group
          # .json is optional. If given, will return 'ok'
          # if not, it redirects to /nodes
          app.get '/node/next/?*?/:node' do
            node, @json = route_parse :node
            begin
              with_url_group(splat_group) { |g| api.trigger_backup node, group: g }
            rescue Oxidized::NodeNotFound
              halt_node_not_found node
            end
            redirect url_for('/nodes') unless @json
            @data = 'ok'
            out
          end

          # use this to attach author/email/message to commit
          app.put '/node/next/?*?/:node' do
            node, @json = route_parse :node
            body = request.body
            # Without the content type application/json, rack has already
            # read the body as form data
            body.rewind if body.respond_to?(:rewind)
            body = body&.read.to_s
            opt = begin
              body.strip.empty? ? {} : JSON.parse(body)
            rescue JSON::ParserError
              nil
            end
            halt_bad_request 'Invalid JSON body' unless opt.is_a?(Hash)
            opt = opt.slice('user', 'email', 'msg', 'from').transform_keys(&:to_sym)
            begin
              with_url_group(splat_group) { |g| api.trigger_backup node, group: g, **opt }
            rescue Oxidized::NodeNotFound
              halt_node_not_found node
            end
            redirect url_for('/nodes') unless @json
            @data = 'ok'
            out
          end

          # URL: /node/show/<group>/<node>[.json]
          # <group> is optional
          app.get '/node/show/?*?/:node' do
            node, @json = route_parse :node
            begin
              @data = filter_node_vars(with_url_group(splat_group) { |g| api.node(node, group: g) })
            rescue Oxidized::NodeNotFound
              halt_node_not_found node
            end
            out :node
          end
        end
      end
    end
  end
end
