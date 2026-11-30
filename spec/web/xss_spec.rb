require_relative '../spec_helper'
require 'cgi/escape'

describe Oxidized::API::WebApp do
  include Rack::Test::Methods

  def app
    Oxidized::API::WebApp
  end

  before do
    @nodes = mock('Oxidized::Nodes')
    app.set(:nodes, @nodes)
    app.set(:configuration, { hide_node_vars: [], mtime_from_versions: false })
  end

  describe 'reflected XSS prevention' do
    # A non-existing node name from the URL is displayed on the 404 page.
    it 'escapes node name on the node not found page' do
      # Use a payload without '/' so it matches /node/show/:node
      malicious = '<img src=x onerror=alert(1)>'
      @nodes.expects(:show).with(malicious).raises(Oxidized::NodeNotFound, 'not found')

      get "/node/show/#{ERB::Util.url_encode(malicious)}"

      _(last_response.status).must_equal 404
      _(last_response.body).must_include('Node not found: &lt;img src=x onerror=alert(1)&gt;')
      _(last_response.body).wont_include('<img src=x onerror=alert(1)>')
    end

    # The following attack scenarios basing on the node name are highly
    # hypothetical. The node name is used to look up the node in Oxidized
    # before the view is rendered, so a non-existing node raises NodeNotFound
    # and the payload is only displayed on the escaped 404 page.
    # Exploiting this would require the ability to manipulate the node names in
    # Oxidized itself (i.e. control over the node source/backend). These tests
    # mock the data layer to reach the rendering path and verify escaping.
    it 'escapes node name in /node/version versions list' do
      # Use a payload without '/' so the routing does not split on rpartition('/')
      malicious = '<img src=x onerror=alert(1)>'
      @nodes.expects(:version).with(malicious, nil).returns([])

      get "/node/version?node_full=#{CGI.escape(malicious)}"

      _(last_response.ok?).must_equal true
      _(last_response.body).must_include('&lt;img src=x onerror=alert(1)&gt;')
      _(last_response.body).wont_include('<img src=x onerror=alert(1)>')
    end

    it 'escapes node name in /node/version/view' do
      malicious = '<script>alert(1)</script>'
      @nodes.expects(:get_version).with(malicious, nil, 'abc123').returns('device config')

      get "/node/version/view?node=#{CGI.escape(malicious)}&group=&oid=abc123&epoch=0&num=1"

      _(last_response.ok?).must_equal true
      _(last_response.body).must_include('&lt;script&gt;alert(1)&lt;/script&gt;')
      _(last_response.body).wont_include('<script>alert(1)</script>')
    end

    it 'escapes node name in /node/version/diffs' do
      malicious = '<script>alert(1)</script>'
      versions = [{ oid: 'C006', time: Time.parse('2025-02-05 19:49:00 +0100') }]
      @nodes.expects(:version).with(malicious, nil).returns(versions)
      @nodes.expects(:get_diff).with(malicious, nil, 'C006', nil).returns(
        { patch: "- old line\n+ new line\n", stat: [1, 1] }
      )

      get "/node/version/diffs?node=#{CGI.escape(malicious)}&group=&oid=C006&epoch=0&num=1"

      _(last_response.ok?).must_equal true
      _(last_response.body).must_include('&lt;script&gt;alert(1)&lt;/script&gt;')
      _(last_response.body).wont_include('<script>alert(1)</script>')
    end

    it 'escapes the search term in attributes and text on /nodes/conf_search' do
      malicious = '"><script>alert(1)</script>'
      @nodes.expects(:list).returns([])

      post '/nodes/conf_search', search_in_conf_textbox: malicious

      _(last_response.ok?).must_equal true
      _(last_response.body).must_include('value="&quot;&gt;&lt;script&gt;alert(1)&lt;/script&gt;"')
      _(last_response.body).must_match(%r{<b>\s*&quot;&gt;&lt;script&gt;alert\(1\)&lt;/script&gt;\s*</b>})
      _(last_response.body).wont_include('<script>alert(1)</script>')
    end
  end

  describe 'stored XSS prevention' do
    it 'escapes node names in /nodes list' do
      malicious = "'><script>alert(1)</script>"
      @nodes.expects(:list).returns(
        [{ name: malicious, ip: '10.0.0.1', model: 'ios',
           full_name: malicious, group: 'default', time: Time.now, mtime: Time.now }]
      )

      get '/nodes'

      _(last_response.ok?).must_equal true
      _(last_response.body).must_include('&#39;&gt;&lt;script&gt;alert(1)&lt;/script&gt;')
      _(last_response.body).wont_include("'><script>alert(1)</script>")
      _(last_response.body).wont_include('<script>alert(1)</script>')
    end

    it 'escapes double quotes of node names in attributes on /nodes' do
      malicious = 'sw" onmouseover="alert(1)'
      @nodes.expects(:list).returns(
        [{ name: malicious, ip: '10.0.0.1', model: 'ios',
           full_name: malicious, group: 'default', time: Time.now, mtime: Time.now }]
      )

      get '/nodes'

      _(last_response.ok?).must_equal true
      _(last_response.body).must_include(
        '<a href="/node/show/sw%22%20onmouseover%3D%22alert%281%29">sw&quot; onmouseover=&quot;alert(1)</a>'
      )
      _(last_response.body).wont_include('onmouseover="alert(1)')
    end

    it 'escapes node names in /nodes/stats' do
      malicious = "'><script>alert(1)</script>"
      stats = mock('Oxidized::Node::Stats')
      stats.stubs(:successes).returns(1)
      stats.stubs(:failures).returns(0)
      stats.stubs(:get).returns(nil)
      node = mock('Oxidized::Node')
      node.stubs(:name).returns(malicious)
      node.stubs(:stats).returns(stats)
      @nodes.stubs(:each).yields(node)

      get '/nodes/stats'

      _(last_response.ok?).must_equal true
      _(last_response.body).must_include('&#39;&gt;&lt;script&gt;alert(1)&lt;/script&gt;')
      _(last_response.body).wont_include("'><script>alert(1)</script>")
      _(last_response.body).wont_include('<script>alert(1)</script>')
    end
  end

  describe 'config content encoding' do
    it 'encodes script tags in device config on /node/version/view' do
      payload = '<script>alert(1)</script>'
      @nodes.expects(:get_version).with('router1', nil, 'abc123').returns(payload)

      get '/node/version/view?node=router1&group=&oid=abc123&epoch=0&num=1'

      _(last_response.ok?).must_equal true
      _(last_response.body).must_include('&lt;script&gt;alert(1)&lt;/script&gt;')
      _(last_response.body).wont_include('<script>alert(1)</script>')
    end

    it 'encodes script tags in diff output on /node/version/diffs' do
      payload_patch = "- <script>alert(1)</script>\n+ safe line\n"
      versions = [{ oid: 'C006', time: Time.parse('2025-02-05 19:49:00 +0100') }]
      @nodes.expects(:version).with('router1', nil).returns(versions)
      @nodes.expects(:get_diff).with('router1', nil, 'C006', nil).returns(
        { patch: payload_patch, stat: [1, 1] }
      )

      get '/node/version/diffs?node=router1&group=&oid=C006&epoch=0&num=1'

      _(last_response.ok?).must_equal true
      _(last_response.body).must_include('&lt;script&gt;alert(1)&lt;/script&gt;')
      _(last_response.body).wont_include('<script>alert(1)</script>')
    end
  end
end
