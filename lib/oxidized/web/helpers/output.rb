module Oxidized
  module API
    module Helpers
      # Output of the responses as JSON, text or HTML
      module Output
        private

        def out(template = :text)
          if @json || (params[:format] == 'json')
            content_type :json
            if @data.is_a?(String)
              JSON.generate(json_text(@data).lines)
            else
              JSON.generate(@data)
            end
          elsif (template == :text) || (params[:format] == 'text' && @data.is_a?(String))
            content_type :text
            @data
          else
            erb template, layout: true
          end
        end

        def halt_node_not_found(node, template = :error)
          @data = "Node not found: #{node}"
          halt 404, out(template)
        end

        def halt_bad_request(message)
          @data = message
          halt 400, out(:error)
        end

        # JSON needs valid UTF-8: other encodings are converted, binary data
        # is replaced by a message
        def json_text(text)
          utf8 = text.dup.force_encoding('UTF-8')
          utf8.valid_encoding? ? utf8 : convert_to_utf8(text)
        end

        # checks if param ends with .json
        # if so, returns param without ".json" and true
        # if not, returns param and false
        def route_parse(param)
          json = false
          e = if param.respond_to?(:to_str)
                param.split '.'
              else
                params[param].to_s.split '.'
              end
          if e.last == 'json'
            e.pop
            json = true
          end
          [e.join('.'), json]
        end
      end
    end
  end
end
