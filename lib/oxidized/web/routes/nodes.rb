module Oxidized
  module API
    module Routes
      # Node list, config search and statistics
      module Nodes
        def self.registered(app)
          # :filter can be "group" or "model"
          # URL: /nodes/group/<GroupName>[.json]
          # URL: /nodes/model/<ModelName>[.json]
          # an optional .json extension returns the data as JSON
          #
          # as GroupName can include /, we use splat to match its value
          # and extract the optional ".json" with route_parse
          app.get '/nodes/:filter/*' do
            value, @json = route_parse params[:splat].first
            @data = api.nodes.select do |node|
              next unless node[params[:filter].to_sym] == value ||
                          (
                            params[:filter].to_sym == :group &&
                            node[params[:filter].to_sym].nil? &&
                            value.to_sym == :default
                          )

              node_list_entry node
            end
            out :nodes
          end

          app.get '/nodes.?:format?' do
            @data = api.nodes.map do |node|
              node_list_entry node
            end
            out :nodes
          end

          app.post '/nodes/conf_search.?:format?' do
            # an empty search term shows the search page without results
            @search_term = params[:search_in_conf_textbox].to_s

            # regex search is the default; the search form on the results page
            # sends 'off' (via a hidden field) when the checkbox is unticked
            @regex_search = params[:search_regex_checkbox] != 'off'
            # preserve the existing case-sensitive default; the search form sends
            # 'off' (via a hidden field) when the checkbox is unticked
            @case_sensitive_search = params[:search_case_sensitive_checkbox] != 'off'
            # snippets returned per node
            @max_matches = conf_search_max_matches params[:search_max_matches]
            # restrict the search to one node (by full_name) and return all of
            # its snippets; @max_matches is kept for the search form
            @search_node = params[:search_node].to_s
            @search_node = nil if @search_node.empty?
            limit = @search_node ? Helpers::ConfSearch::CONF_SEARCH_MAX_HITS : @max_matches
            @nodes_match = []
            begin
              pattern = @regex_search ? @search_term : Regexp.escape(@search_term)
              options = @case_sensitive_search ? 0 : Regexp::IGNORECASE
              regexp = Regexp.new pattern, options, **conf_search_regexp_timeout
            rescue RegexpError => e
              @error = "Invalid regular expression: #{e.message}"
            end

            unless @error || @search_term.empty?
              begin
                @nodes_match = conf_search_nodes regexp, limit, @search_node
              rescue Helpers::ConfSearch::SearchTimeoutError
                @nodes_match = []
                @error = "The search took longer than #{settings.conf_search_timeout} seconds " \
                         'and was aborted, please narrow it down'
              rescue StandardError => e
                raise unless regexp_timeout_error? e

                # abort the whole search on the first timeout
                @nodes_match = []
                @error = 'The regular expression took too long to evaluate, please simplify it'
              end
            end

            if @error
              status 400
              @data = { error: @error }
            else
              @data = @nodes_match
            end
            out :conf_search
          end

          app.get '/nodes/stats.?:format?' do
            # keyed by the full name, as a node name may exist in several groups
            @data = api.node_stats.to_h do |stats|
              [[stats[:group], stats[:name]].compact.join('/'), stats.slice(:counter, :history, :mtimes)]
            end
            out :stats
          end
        end
      end
    end
  end
end
