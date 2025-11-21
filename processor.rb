# processor.rb
require 'csv'
require 'logger'
require 'concurrent'
require 'dotenv/load'
require_relative 'metadata_fetcher'
require_relative 'email_generator'
require_relative 'utils'

# Configuration
INPUT_CSV_PATH = 'input.csv'
OUTPUT_CSV_PATH = 'output.csv'
FAILED_CSV_PATH = 'failed_entries.csv'
CONCURRENCY_LIMIT = 40 # Adjust based on your machine and OpenAI rate limits
OPENAI_API_KEY = ENV['OPENAI_API_KEY'] || 'your_openai_api_key_here'

# Initialize Loggers

def main
  error_logger = Logger.new('error.log')
  progress_logger = Logger.new('progress.log')
  progress_logger.info("Script started.")

  # Read already processed emails
  processed_emails = Utils.read_processed_emails(OUTPUT_CSV_PATH, progress_logger)

  # Prepare CSV Writer
  csv_headers = [
    'Industry', 'Source', 'Linkedin', 'Email', 'Name', 'Phone number', 'User job title',
    'Company name', 'Company url', 'Company locality', 'Location',
    'Metadata', 'CompetitorAnalysis',
    'Subject1', 'Body1', 'Subject2', 'Body2', 'Subject3', 'Body3', 'Subject4', 'Body4'
  ]

  csv_writer = CSV.open(OUTPUT_CSV_PATH, 'a+', headers: true)
  unless File.size?(OUTPUT_CSV_PATH) && !File.zero?(OUTPUT_CSV_PATH)
    csv_writer << csv_headers
  end

  # Create a thread pool
  pool = Concurrent::FixedThreadPool.new(CONCURRENCY_LIMIT)

  # To synchronize writes to CSV
  write_mutex = Mutex.new

  # Counters
  total = Concurrent::AtomicFixnum.new(0)
  processed = Concurrent::AtomicFixnum.new(0)

  # Handle Interrupt signal for graceful shutdown
  Signal.trap("INT") do
    progress_logger.info("Interrupt received. Shutting down gracefully...")
    pool.shutdown
    pool.wait_for_termination
    csv_writer.close
    progress_logger.info("Script terminated by user. Total processed: #{processed.value}")
    exit
  end

  begin
    CSV.foreach(INPUT_CSV_PATH, headers: true) do |row|
      total.increment

      email = row['Email']
      if email.nil? || email.strip.empty?
        write_mutex.synchronize do
          error_logger.error("No valid email for row: #{row.to_h}")
        end
        next
      end
      email = email.strip.downcase

      # Check if the email has already been processed
      if processed_emails[email]
        progress_logger.info("Skipping already processed email: #{email}")
        next
      end

      url = Utils.get_url(row, error_logger)
      # Add work to the thread pool
      pool.post do
        begin
          # Fetch Metadata and Competitor Analysis
          metadata_result = MetadataFetcher.process_row(row, OPENAI_API_KEY, error_logger)
          metadata = metadata_result['metadata']
          competitor_analysis = metadata_result['competitor_analysis']
          # Generate Email Sequence

          email_sequences = metadata && !metadata.empty? && competitor_analysis && !competitor_analysis.empty? ? EmailGenerator.generate_email_sequence(row, metadata, competitor_analysis, OPENAI_API_KEY, error_logger) : [nil, nil, nil, nil]
          # Write to CSV
          write_mutex.synchronize do
            csv_writer << [
              row['Industry'],
              row['Source'],
              row['Linkedin'],
              row['Email'],
              row['Name'],
              row['Phone number'],
              row['User job title'],
              row['Company name'],
              url,
              row['Company locality'],
              row['Location'],
              metadata.to_json,
              competitor_analysis,
              email_sequences[0],
              email_sequences[1],
              email_sequences[2],
              email_sequences[3],
              email_sequences[4],
              email_sequences[5],
              email_sequences[6],
              email_sequences[7]
            ]
            csv_writer.flush # Ensure data is written to file immediately
          end

          processed_emails[email] = true
          processed.increment
          progress_logger.info("Processed #{processed.value}/#{total.value}: #{email}")

        rescue StandardError => e
          write_mutex.synchronize do
            error_logger.error("Error processing email #{email}: #{e.message}")
          end
        end
      end
    end

    # Wait for all threads to complete before shutting down the pool
    pool.shutdown
    pool.wait_for_termination

  rescue StandardError => e
    error_logger.error("Failed during CSV processing: #{e.message}")
  ensure
    # Close all resources once everything is done
    csv_writer.close
    progress_logger.info("Script finished. Total processed: #{processed.value}")
  end
end

# Execute the main function
main
