require_relative '../spec_helper'

describe Oxidized::API::WebApp do
  include Rack::Test::Methods

  def app
    Oxidized::API::WebApp
  end

  before do
    @api = mock('Oxidized::Extensions::API').responds_like(Oxidized::Extensions::API)
    app.set(:api, @api)
    app.set(:configuration, { hide_node_vars: [], mtime_from_versions: false })
  end

  describe 'layout' do
    it 'renders the head, the view and the footer in one html document' do
      @api.expects(:nodes).returns([])

      get '/nodes'

      _(last_response.ok?).must_equal true
      body = last_response.body
      _(body).must_match(/\A<!DOCTYPE html>\s*<html lang="en">/)
      _(body).must_include '<title>oxidized</title>'
      _(body).must_include 'Oxidized-web v.' \
                           "#{Oxidized::API::WEB_VERSION}, Oxidized v.#{Oxidized::VERSION}"
      _(body).wont_include '&lt;'

      positions = ['<head>', '</head>', '<nav ', 'id="nodesTable"', '<footer ', '</html>'].map do |tag|
        body.index(tag)
      end
      _(positions).wont_include nil
      _(positions).must_equal positions.sort
    end

    it 'prefixes asset and navigation urls with the script name' do
      @api.expects(:nodes).returns([])

      get '/nodes', {}, 'SCRIPT_NAME' => '/oxidized'

      _(last_response.ok?).must_equal true
      body = last_response.body
      _(body).must_include '<script src="/oxidized/weblibs/jquery.js"></script>'
      _(body).must_include 'href="/oxidized/weblibs/bootstrap.css"'
      _(body).must_include 'href="/oxidized/css/oxidized.css"'
      _(body).must_include 'href="/oxidized/images/favicon.ico"'
      _(body).must_include '<script src="/oxidized/scripts/oxidized.js"></script>'
      _(body).must_include 'href="/oxidized/"'
      _(body).must_include 'src="/oxidized/images/oxidizing_40px.png"'
      _(body).must_include 'href="/oxidized/nodes/stats"'
      _(body).must_include 'href="/oxidized/admin"'
      _(body).must_include 'action="/oxidized/nodes/conf_search"'
    end

    it 'marks the stats menu entry as active on the stats page only' do
      stats_link = %r{<a(?=[^>]*\bhref="/nodes/stats")(?=[^>]*\bclass="nav-link active")[^>]*>Stats</a>}

      @api.expects(:nodes).returns([])
      get '/nodes'
      _(last_response.body).wont_match stats_link

      @api.expects(:node_stats).returns([])
      get '/nodes/stats'
      _(last_response.body).must_match stats_link
    end

    it 'shows the refresh button next to the theme toggle on every page' do
      get '/admin'

      body = last_response.body
      _(body).must_match(/<button[^>]*id="refresh-page"[^>]*onclick="history.go\(\);"/)
      _(body.index('id="refresh-page"')).must_be :<, body.index('id="theme-toggle"')
      _(body).wont_include 'Refresh page</button>'
    end

    it 'marks the admin menu entry as active on the admin page only' do
      admin_link = %r{<a(?=[^>]*\bhref="/admin")(?=[^>]*\bclass="nav-link active")[^>]*>Admin</a>}

      @api.expects(:nodes).returns([])
      get '/nodes'
      _(last_response.body).wont_match admin_link

      get '/admin'
      _(last_response.body).must_match admin_link
    end
  end
end
