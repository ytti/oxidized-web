# Needed to get the error output on the console and not in last_response.body
ENV['APP_ENV'] = 'test'

require 'simplecov'
SimpleCov.command_name 'Minitest'
SimpleCov.start

require 'minitest/autorun'
require 'rack/test'
require 'oxidized'
require 'oxidized/web'
require 'oxidized/web/webapp'
require 'mocha/minitest'
