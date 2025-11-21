require 'csv'
require 'charlock_holmes'
require 'json'

# Define input and output file paths
input_file = 'output.csv'
output_file = 'filtered_output.csv'

# Initialize Charlock Holmes detector
detector = CharlockHolmes::EncodingDetector.new

# Define a method to automatically detect and fix encoding
def fix_encoding(value, detector)
  return '' if value.nil?

  # Ensure the value is a string
  value = value.to_s

  # Detect encoding
  detection = detector.detect(value)
  if detection
    encoding = detection[:encoding]
    # Convert to UTF-8, replacing invalid or undefined characters
    begin
      fixed_text = CharlockHolmes::Converter.convert(value, encoding, 'UTF-8')
      # Further scrub any remaining invalid characters
      fixed_text = fixed_text.scrub('')
      return fixed_text
    rescue
      # If conversion fails, fall back to replacing invalid bytes
      return value.encode('UTF-8', 'binary', invalid: :replace, undef: :replace, replace: '')
    end
  else
    # If encoding couldn't be detected, attempt to force encode to UTF-8
    return value.encode('UTF-8', 'binary', invalid: :replace, undef: :replace, replace: '')
  end
end

# Define a method to ensure all values are strings before writing to CSV
def ensure_string(value)
  if value.is_a?(Hash) || value.is_a?(Array)
    value.to_json
  else
    value.to_s
  end
end

# Read the input CSV and filter rows
begin
  csv_options = { headers: true, return_headers: false }
  filtered_rows = []
  headers = nil

  CSV.foreach(input_file, csv_options) do |row|
    # Initialize headers on first iteration
    headers ||= row.headers

    metadata = row['Metadata']&.strip
    # Skip rows where Metadata is exactly '{}'
    next if metadata == '{}'

    # Clean each field in the row
    cleaned_row = {}
    row.each do |header, value|
      cleaned_value = fix_encoding(value, detector)
      cleaned_row[header] = ensure_string(cleaned_value)
    end

    filtered_rows << cleaned_row
  end

  # Write to the output CSV
  CSV.open(output_file, 'w', write_headers: true, headers: headers) do |csv|
    filtered_rows.each do |row|
      csv << row
    end
  end

  puts "Filtered and cleaned CSV has been written to #{output_file}."

rescue Errno::ENOENT
  puts "Input file '#{input_file}' not found."
rescue CSV::MalformedCSVError => e
  puts "There was a problem parsing the CSV file: #{e.message}"
rescue => e
  puts "An unexpected error occurred: #{e.message}"
end
