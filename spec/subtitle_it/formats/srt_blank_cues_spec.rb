require File.expand_path(File.dirname(__FILE__) + '/../../spec_helper')

# Cues without text, followed by a run of blank lines with mixed line endings
# (CRLF, LF, CRLF, CRLF), as in a real upload. The split on blank lines left one
# at the head of the next block, and the parser took the cue number for the
# timing: the cue lost its times, to_webvtt wrote a bare " --> ", and WebVTT
# readers raised on it.
describe Formats, 'cues without text' do
  def blank_cue(n)
    "#{n}\r\n00:00:0#{n},000 --> 00:00:0#{n},900\r\n\n\r\n\r\n"
  end

  def parse(raw)
    SubtitleIt::Subtitle.new(dump: raw, format: 'srt')
  end

  let(:last_cues) { "7\r\n00:00:38,201 --> 00:00:39,201\r\n- Bine.\r\n\r\n8\r\n00:00:40,000 --> 00:00:41,000\r\nDa." }

  it 'keeps the times of every cue' do
    lines = parse((1..6).map { |n| blank_cue(n) }.join + last_cues).lines
    expect(lines.map { |l| l.time_on.to_s }).to eq(%w[00:00:01.000 00:00:02.000 00:00:03.000 00:00:04.000
                                                      00:00:05.000 00:00:06.000 00:00:38.201 00:00:40.000])
    expect(lines.last(2).map(&:text)).to eq(['- Bine.', 'Da.'])
  end

  it 'keeps the text of a cue that follows a blank one' do
    lines = parse(blank_cue(1) + "2\r\n00:00:02,000 --> 00:00:02,900\r\nFirst words\r\n\r\n" + last_cues).lines
    expect(lines[1].time_on.to_s).to eq('00:00:02.000')
    expect(lines[1].text).to eq('First words')
  end

  it 'reads a first cue without a number' do
    lines = parse("00:00:03,000 --> 00:00:04,000\nTwo\n\n" + last_cues).lines
    expect(lines[0].time_on.to_s).to eq('00:00:03.000')
    expect(lines[0].text).to eq('Two')
  end

  it 'writes WebVTT where every timing line is complete' do
    vtt = parse((1..6).map { |n| blank_cue(n) }.join + last_cues).to_webvtt
    timings = vtt.lines.grep(/-->/)
    expect(timings.size).to eq(8)
    expect(timings).to all(match(/\A\d\d:\d\d:\d\d\.\d{3} --> \d\d:\d\d:\d\d\.\d{3}\n?\z/))
  end

  it 'leaves out of WebVTT a cue whose end time is missing' do
    vtt = parse("1\n00:00:01,000 -->\nBroken\n\n" + last_cues).to_webvtt
    expect(vtt.lines.grep(/-->/).size).to eq(2)
    expect(vtt).to include('- Bine.')
  end

  it 'survives a round trip through SRT' do
    once = parse((1..6).map { |n| blank_cue(n) }.join + last_cues).to_srt
    expect(parse(once).lines.map { |l| l.time_on.to_s }.compact.size).to eq(8)
    expect(parse(once).lines.map(&:time_on)).not_to include(nil)
  end
end
