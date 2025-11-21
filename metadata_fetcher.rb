# metadata_fetcher.rb

require 'httparty'
require 'nokogiri'
require_relative 'utils'

module MetadataFetcher
  def self.process_row(row, api_key, error_logger, max_retries = 0)
    url = Utils.get_url(row, error_logger)
    return { 'metadata' => {}, 'competitor_analysis' => nil } unless url

    attempts = 0
    begin
      attempts += 1

      # Fetch website HTML
      response = HTTParty.get(url, timeout: 10)
      if response.code != 200
        raise "HTTP Error: #{response.code}"
      end
      html = response.body

      # Extract metadata
      metadata = extract_metadata(html)
      body_text = extract_body_text(html)
      metadata['body_text'] = body_text

      competitor_analysis = nil
      # Check if metadata includes description or body
      if metadata['description'].to_s.strip != '' || body_text.to_s.strip != ''
        # Prepare prompts
        system_prompt, user_prompt = build_prompts_for_competitor_analysis(row, metadata, url)

        # Call OpenAI API
        competitor_analysis = call_openai(system_prompt, user_prompt, api_key)
      end

      {
        'metadata' => metadata,
        'competitor_analysis' => competitor_analysis
      }

    rescue StandardError => e
      if attempts <= max_retries
        error_logger.error("Attempt #{attempts} - Error processing URL #{url}: #{e.message}. Retrying in #{2 ** attempts} seconds...")
        sleep(1 ** attempts) # Exponential backoff
        retry
      else
        error_logger.error("Failed to process URL #{url} after #{max_retries} attempts: #{e.message}")
        return {
          'metadata' => {},
          'competitor_analysis' => nil
        }
      end
    end
  end


  def self.extract_metadata(html)
    doc = Nokogiri::HTML(html)
    {
      title: doc.at('title')&.text&.strip || '',
      description: doc.at("meta[name='description']")&.[]('content')&.strip || '',
      keywords: doc.at("meta[name='keywords']")&.[]('content')&.strip || ''
    }
  end

  def self.extract_body_text(html)
    doc = Nokogiri::HTML(html)
    # Remove script and style tags
    doc.css('script, style, noscript').remove
    # Get text and clean it
    text = doc.text.gsub(/\s+/, ' ').strip
    text.length > 50000 ? "#{text[0...50000]}..." : text
  end

  def self.build_prompts_for_competitor_analysis(row, metadata, url)
    system_prompt = <<~PROMPT
      **Company Details:**
      - **Role:** #{row['User job title'] || "CTO/Owner"}
      - **Objective:** Conduct a competitor analysis report to identify competitors' strategies and determine practical modules or features to build that will position our company as a market leader.
      - **Focus:** Utilize all Gen AI solutions to enhance our offerings.

      **Instructions:**
      1. **Competitor Analysis:**
        - Identify and analyze key competitors in our industry.
        - Highlight their strengths, weaknesses, strategies, and the technologies they are leveraging.

      2. **Strategic Recommendations:**
        - Suggest **no more than two** highly practical and feasible modules or features that we can develop using Gen AI.
        - Ensure these solutions are straightforward ("no-brainer") and have the potential to significantly boost our business growth and revenue.
        - Provide detailed, step-by-step guidance on how to implement each solution, including example use cases.

      3. **Presentation:**
        - Frame the recommendations as if explaining to non-technical stakeholders, such as venture capitalists.
        - Emphasize how these solutions will help us become market leaders and drive profitability.

      **Output Format:**
      - Provide the response in **JSON** format.
      - Structure the JSON to include the following for each solution:
        - **Solution Name**
        - **Description**
        - **Implementation Steps**
        - **Example Use Cases**

      **Example JSON Structure:**
      ```json
      {
        "solutions": [
          {
            "solutionName": "AI-Powered Customer Support Chatbot",
            "description": "A chatbot that uses natural language processing to handle customer inquiries 24/7, improving response times and customer satisfaction.",
            "implementationSteps": [
              "Integrate a Gen AI chatbot platform into our existing customer service system.",
              "Train the chatbot with our product FAQs and common customer queries.",
              "Deploy the chatbot on our website and mobile app.",
              "Monitor performance and continuously update the knowledge base based on customer interactions."
            ],
            "exampleUseCases": [
              "Handling frequently asked questions without human intervention.",
              "Providing personalized product recommendations based on customer queries."
            ]
          },
          {
            "solutionName": "Predictive Analytics for Sales Optimization",
            "description": "Utilize AI to analyze sales data and predict future trends, enabling more informed decision-making and targeted marketing strategies.",
            "implementationSteps": [
              "Collect and organize historical sales data from various channels.",
              "Implement a Gen AI predictive analytics tool to process and analyze the data.",
              "Generate actionable insights and forecasts based on the analysis.",
              "Integrate the insights into our sales and marketing strategies to optimize performance."
            ],
            "exampleUseCases": [
              "Forecasting product demand to manage inventory efficiently.",
              "Identifying high-potential customer segments for targeted marketing campaigns."
            ]
          }
        ]
      }
      PROMPT

      user_prompt = <<~PROMPT
        Company Details:
        **Company Name**: #{row['Company name']}
        **Company URL**: #{url}
        **Location**: #{row['Location']}
        **Title**: #{metadata['title']}
        **Description**: #{metadata['description']}
        **Website Content**: #{metadata['body_text']}
      PROMPT

    [system_prompt, user_prompt]
  end

  def self.call_openai(system_prompt, user_prompt, api_key)
    response = HTTParty.post('https://api.openai.com/v1/chat/completions',
      headers: {
        'Content-Type' => 'application/json',
        'Authorization' => "Bearer #{api_key}"
      },
      body: {
        model: "gpt-4o-mini", # Ensure the model name is correct
        messages: [
          { role: 'system', content: system_prompt },
          { role: 'user', content: user_prompt }
        ],
        temperature: 1,
        max_tokens: 7623,
        top_p: 1,
        frequency_penalty: 0,
        presence_penalty: 0,
        response_format: {
          "type": "json_object"
        },
      }.to_json,
      timeout: 60
    )
    if response.code == 200
      json = JSON.parse(response.body)
      if json['choices'] && json['choices'].any?
        content = json['choices'][0]['message']['content'].strip
        content
      else
        raise "No choices returned from OpenAI API"
      end
    else
      error_message = JSON.parse(response.body)['error']['message'] rescue response.body
      raise "OpenAI API Error #{response.code}: #{error_message}"
    end
  end
end
