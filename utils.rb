# utils.rb

require 'csv'

module Utils
  def self.read_processed_emails(output_csv_path, progress_logger)
    processed_emails = {}
    if File.exist?(output_csv_path)
      begin
        CSV.foreach(output_csv_path, headers: true) do |row|
          email = row['Email']
          if email && !email.strip.empty?
            processed_emails[email.strip.downcase] = true
          end
        end
        progress_logger.info("Loaded #{processed_emails.size} processed emails from #{output_csv_path}.")
      rescue StandardError => e
        progress_logger.error("Failed to read #{output_csv_path}: #{e.message}")
      end
    else
      progress_logger.info("#{output_csv_path} does not exist. Starting fresh.")
    end
    processed_emails
  end

  def self.get_url(row, error_logger)
    url = row['Company url']

    # If Company url is missing, extract it from the email domain
    if url.nil? || url.strip.empty?
      email = row['Email']
      if email && email.include?('@')
        domain = email.split('@').last
        url = "http://www.#{domain}" # or use https if you know for sure
      else
        error_logger.error("Cannot derive URL, no valid email for row: #{row['Email']}")
        return nil
      end
    end
    url.strip.downcase # Normalize the URL
  end
end
