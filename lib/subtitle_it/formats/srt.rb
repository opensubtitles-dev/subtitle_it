require "logging"
# SubtitleIt
# SRT - Subrip format
#
# N
# 00:55:21,600 --> 00:55:27,197
# lt's not even 20 years. You've sold the
# casinos and made fortunes for all of us.
#
# Where N is the sub index number
#
module Formats
  include PlatformEndLine

  def endl
    endline(@raw)
  end

  def parse_srt
    @logger = Logging.logger("log/srt_logger.log")
    @logger.level = :debug
    # @logger.add_appenders \
    #     Logging.appenders.file('srt_logger.log')
    #@logger.debug("DEBUG parse_srt 00.  @raw:\n#{@raw}\n.......................")
    # puts "DEBUG parse_srt 00.  @raw:\n#{@raw}\n......................."
    # @raw=fix_srt_empty_lines_s(@raw)
    @frmted = fix_srt_empty_lines_gpt(@raw)
    #  @logger.debug("DEBUG parse_srt 01.  formatted:\n#{@raw}\n.......................\n#{@frmted }")
    @frmted.split(endl * 2).inject([]) do |final, line|
      line = line.split(endl)

      # A block with no timestamp line is not a cue. It is what a blank line
      # INSIDE a cue's text looks like after the split on blank lines above:
      #
      #     12
      #     00:01:02,000 --> 00:01:04,000
      #     first half
      #
      #     second half          <- arrives here as a block of its own
      #
      # Machine translation produces exactly this (two alternatives separated
      # by an empty line), and so do hand-edited uploads.
      #
      # This branch used to end on a logger call, so the block's value -- and
      # therefore inject's accumulator -- became `true`, and the NEXT block
      # raised "undefined method '<<' for true". One stray blank line made the
      # whole file unparseable. Keep the text with the cue it belongs to and,
      # whatever happens, hand the accumulator back.
      if line.none? { |l| l.include?("-->") }
        orphan = line.map(&:strip).reject(&:empty?)
        previous = final.last
        if previous && !previous.text.nil? && orphan.any? && !orphan.all? { |l| l =~ /\A\d+\z/ }
          previous.text = [previous.text, *orphan].reject(&:empty?).join("|")
        else
          @logger.debug("parse_srt dropped a block with no timestamp: #{line.inspect}")
        end
        next final
      end

      # Find the timing line instead of assuming it is the second one: after a
      # cue without text, a leftover blank line can sit before the number, and
      # the first cue may have no number. Taking the wrong line for the timing
      # gave a cue without times, and its text was lost.
      timing_at = line.index { |l| l.include?("-->") }
      time_on, time_off = line[timing_at].gsub(": ", ":").split("-->").map(&:strip)
      text = line.drop(timing_at + 1).join("|")
      final << SubtitleIt::Subline.new(time_on, time_off, text)
      final
    end
  end

  def to_srt
    @logger = Logging.logger("log/srt_logger.log")

    out = []
    @lines.each_with_index do |l, i|
      # @logger.debug("to_srt >>> to_srt time on:#{l.time_on} time off:#{l.time_off} i:#{i}")
      unless l.time_on.nil? && l.time_off.nil?
        out << "#{i + 1}"
        out << "%s --> %s" % [l.time_on.to_s(","), l.time_off.to_s(",")]
        # out << '%s --> %s' % [l.time_on.to_s, l.time_off.to_s]
        #out << '%s --> %s' % [l.time_on.to_s, l.time_off.to_s]
        out << (l.text ? l.text.gsub("|", endl) : " ") + endl
      end
    end
    out.join(endl)
  end

  def fix_srt_empty_lines_gpt(content)
    # puts "\n............\norig:\n"+content
    lines = content.split("\n")

    # Iterate through the lines and replace lines with only whitespace after a number and before a timestamp with "...\n"
    # and remove lines with only whitespace after a timestamp and before a subtitle
    processed_lines = lines.each_with_index.map do |line, index|
      if index > 0 && index < lines.length - 1 && lines[index - 1].include?(" --> ") && line =~ /^\s*$/
        if lines[index + 1].match(/^\d+$/)
          "...\n"
        elsif lines[index + 1] !~ /^\s*$/ && lines[index + 1] !~ / --> /
          nil
        else
          line
        end
      else
        line
      end
    end.compact
    processed_s = processed_lines.join("\n")
    #  puts "\n............\nprocessed:\n"+ processed_s
    processed_s
  end

  def fix_srt_empty_lines_s(content)
    # content.gsub!(/(.*?\d\d:\d\d:\d\d[,\.]\d{3}\s+--\>\s+\d\d:\d\d:\d\d[,\.]\d{3})\s*(.*)/, "\\1\r\n\\2")
    #content.gsub!(/(.*?\d\d:\d\d:\d\d[,\.]\d{3}\s+--\>\s+\d\d:\d\d:\d\d[,\.]\d{3}\s*.*? *\r?\n *\r?\n)(?:\s*)(.*)/, "\\1\\2").strip!
    el = endline(content)
    arcontent = content.split(el)
    #arcontent.reverse!
    #arcontent.each_with_index do |ar,i|
    #  if ar.blank? || ar=="\n"
    #    arcontent.delete_at(i)
    #  else
    #    break
    #  end
    # end
    # arcontent.reverse!
    #

    arcontent.each_with_index do |line, i|
      pattern = (/\d{2}:\d{2}:\d{2},\d{3}?.*/)
      if line.match(pattern)
        #  puts "matching at line #{i}, content: >#{line}<"
        if arcontent[i + 1] && arcontent[i + 1].blank?
          #  puts "text content for line #{i} is empty, replace by space  => >#{arcontent[i+1]}<"
          # arcontent[i+1]=":..:"
          arcontent[i + 1] = "   "
        end
      end
    end
    newcontent = arcontent.join(endline(content))
    return newcontent
  end

  def fix_srt_empty_lines(content)
    #   content.gsub!(/(.*?\d\d:\d\d:\d\d[,\.]\d{3}\s+--\>\s+\d\d:\d\d:\d\d[,\.]\d{3}\s[\r\n]*.*?[\r\n]{2})(?:[\r\n]*\s*)+(.*)/, '\\1\\2')
    #   content=content.gsub(/(.*?\d\d:\d\d:\d\d[,\.]\d{3}\s+--\>\s+\d\d:\d\d:\d\d[,\.]\d{3}\s[\r\n]*.*?[\r\n]{2})(?:[\r\n]*\s*)+(.*)/, '\\1\\2').strip!

    #remove newlines after timestamp
    content.gsub!(/(.*?\d\d:\d\d:\d\d[,\.]\d{3}\s+--\>\s+\d\d:\d\d:\d\d[,\.]\d{3})\s*(.*)/, "\\1\r\n\\2")

    #remove newlines in text
    content.gsub!(/(.*?\d\d:\d\d:\d\d[,\.]\d{3}\s+--\>\s+\d\d:\d\d:\d\d[,\.]\d{3}\s*.*? *\r?\n *\r?\n)(?:\s*)(.*)/, "\\1\\2").strip!

    el = endline(content)
    arcontent = content.split(el)
    #arcontent.reverse!
    #arcontent.each_with_index do |ar,i|
    #  if ar.blank? || ar=="\n"
    #    arcontent.delete_at(i)
    #  else
    #    break
    #  end
    # end
    # arcontent.reverse!
    #

    arcontent.each_with_index do |line, i|
      pattern = (/\d{2}:\d{2}:\d{2},\d{3}?.*/)
      if line.match(pattern)
        #  puts "matching at line #{i}, content: >#{line}<"
        if arcontent[i + 1] && arcontent[i + 1].blank?
          #  puts "text content for line #{i} is empty, replace by space  => >#{arcontent[i+1]}<"
          # arcontent[i+1]=":..:"
          arcontent[i + 1] = "   "
        end
      end
    end
    newcontent = arcontent.join(endline(content))
    return newcontent
  end
end

# looks like subrip accepts some styling:
#     sdict.add(new StyledFormat(ITALIC, "i", true));
#     sdict.add(new StyledFormat(ITALIC, "/i", false));
#     sdict.add(new StyledFormat(BOLD, "b", true));
#     sdict.add(new StyledFormat(BOLD, "/b", false));
#     sdict.add(new StyledFormat(UNDERLINE, "u", true));
#     sdict.add(new StyledFormat(UNDERLINE, "/u", false));
#     sdict.add(new StyledFormat(STRIKETHROUGH, "s", true));
#     sdict.add(new StyledFormat(STRIKETHROUGH, "/s", false));
