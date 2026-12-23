require 'sinatra/base'
require 'sinatra/url_for'
require 'tilt/erubi'
module Oxidized
  module API
    require 'oxidized/web/version'
    require 'oxidized/web/helpers/conf_search'
    require 'oxidized/web/helpers/formatting'
    require 'oxidized/web/helpers/node_list'
    require 'oxidized/web/helpers/output'
    require 'oxidized/web/helpers/stats'
    require 'oxidized/web/helpers/url'
    require 'oxidized/web/helpers/versions'
    require 'oxidized/web/routes/nodes'
    require 'oxidized/web/routes/node'
    require 'oxidized/web/routes/node_version'

    class WebApp < Sinatra::Base
      include SemanticLogger::Loggable

      helpers Sinatra::UrlForHelper, Helpers::ConfSearch, Helpers::Formatting, Helpers::NodeList,
              Helpers::Output, Helpers::Stats, Helpers::Url, Helpers::Versions
      set :public_folder, proc { File.join(root, 'public') }
      # No debug page with backtrace and request headers on errors even when Sinatra
      # runs in development mode (APP_ENV is not set). Errors are logged by
      # the error block below instead.
      set :show_exceptions, false
      set :dump_errors, false
      # <%= escapes HTML, <%== outputs it unescaped
      set :erb, { escape_html: true }
      # Timeout in seconds for the config search regexp, to protect against
      # ReDoS. It limits each single regexp match on a config, not the whole
      # search. When one match takes longer, the whole search is aborted with
      # an error.
      # Regexp timeouts need Ruby >= 3.2; on older Rubies there is no timeout.
      set :conf_search_regexp_timeout, 1.0
      # Timeout in seconds for the whole config search. It is checked between
      # the matches, so it cannot interrupt a single slow regexp match.
      set :conf_search_timeout, 30
      # The thread-safe API of oxidized, replaced by a mock in the specs
      set :api, proc { Oxidized::Extensions::API }

      if ENV["BASIC_AUTH_USERNAME"] && ENV["BASIC_AUTH_PASSWORD"]
        use Rack::Auth::Basic, "Restricted Area" do |username, password|
          username == ENV["BASIC_AUTH_USERNAME"] and password == ENV["BASIC_AUTH_PASSWORD"]
        end
      end

      get '/' do
        redirect url_for('/nodes')
      end

      get '/favicon.ico' do
        redirect url_for('/images/favicon.ico')
      end

      get '/admin' do
        erb :admin, layout: true
      end

      get '/reload.?:format?' do
        logger.warn '/reload: the parameter node is ignored, the whole list of nodes is reloaded' if params[:node]
        api.reload_source
        @data = 'reloaded list of nodes'
        out
      end

      register Routes::Nodes, Routes::Node, Routes::NodeVersion

      # The node name exists in several groups and no group was given
      error Oxidized::AmbiguousNode do
        @data = env['sinatra.error'].message
        status 400
        out(:error)
      end

      # The output of the node does not support the request (e.g. versions
      # with the output file)
      error Oxidized::NotSupported do
        @data = env['sinatra.error'].message
        status 501
        out(:error)
      end

      error do
        boom = env['sinatra.error']
        logger.error "#{request.request_method} #{request.path}", boom
        @data = 'Internal Server Error'
        begin
          content_type :html
          out(:error)
        rescue StandardError => e
          # An exception here would reach puma, which shows the backtrace
          logger.error 'Rendering the error page failed', e
          content_type :text
          @data
        end
      end

      private

      def api
        settings.api
      end

      def filter_node_vars(node)
        node[:vars] = hidden_node_vars(node[:vars])
        node
      end

      # Copy of +vars+ with the vars of the setting hide_node_vars replaced by
      # '<hidden>', or nil when +vars+ is not a hash.
      def hidden_node_vars(vars)
        return unless vars.is_a?(Hash)

        # Make sure we work on strings (Oxidized <= 0.34.1 uses symbols)
        vars = vars.transform_keys(&:to_s)
        Array(settings.configuration[:hide_node_vars]).each do |key|
          vars[key.to_s] = '<hidden>' if vars.has_key?(key.to_s)
        end
        vars
      end
    end
  end
end
