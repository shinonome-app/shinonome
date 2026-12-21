# frozen_string_literal: true

# URL を保存する属性の検証。値の全体が http(s) の URL であることを確かめる
RSpec.shared_examples 'an http url attribute' do |attribute = :url|
  def url_errors(record, attribute, value)
    record.public_send(:"#{attribute}=", value)
    record.valid?
    record.errors[attribute]
  end

  ['http://example.com', 'https://example.com/path?q=1#top', 'HTTPS://EXAMPLE.COM/', 'https://例え.example/パス'].each do |value|
    it "accepts #{value.inspect}" do
      expect(url_errors(subject, attribute, value)).to be_empty
    end
  end

  it 'strips surrounding whitespace before saving' do
    subject.public_send(:"#{attribute}=", " https://example.com/\n")
    expect(subject.public_send(attribute)).to eq('https://example.com/')
  end

  [
    'javascript:alert(1)//http://example.com',
    'data:text/html,x#https://example.com',
    ' javascript:alert(1)',
    "javascript:alert(1)\nhttp://example.com",
    'http://example.com/a b',
    'ftp://example.com/',
    '//example.com/',
    'example.com',
    'http://'
  ].each do |value|
    it "rejects #{value.inspect}" do
      expect(url_errors(subject, attribute, value)).not_to be_empty
    end
  end
end
