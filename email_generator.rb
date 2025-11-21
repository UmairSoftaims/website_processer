# email_generator.rb

require 'httparty'
require 'json'
require_relative 'utils'

module EmailGenerator

  def self.generate_email_sequence(row, metadata, competitor_analysis, api_key, error_logger, max_retries = 3)
    attempts = 0
    url = Utils.get_url(row, error_logger)
    begin
      attempts += 1

      # Prepare the prompts
      system_prompt, user_prompt = build_prompts_for_email_sequence(row, metadata, competitor_analysis, url)

      # Call OpenAI API
      email_sequence = call_openai(system_prompt, user_prompt, api_key)

      # Extract individual emails
      sequences = extract_email_sequences(email_sequence)

      sequences # Return the array of email sequences

    rescue StandardError => e
      if attempts <= max_retries
        error_logger.error("Attempt #{attempts} - Error generating email sequence for #{row['Email']}: #{e.message}. Retrying in #{2 ** attempts} seconds...")
        sleep(2 ** attempts)
        retry
      else
        error_logger.error("Failed to generate email sequence for #{row['Email']} after #{max_retries} attempts: #{e.message}")
        return [nil, nil, nil, nil]
      end
    end
  end

  def self.build_prompts_for_email_sequence(row, metadata, competitor_analysis, url)
    sender_name = "Jerry Brown"
    sender_position = "Marketing Manager"

    company_name = row['Company name'] || 'Unknown Company'
    company_website = url || 'Unknown Website'
    company_location = row['Location'] || 'Unknown Location'
    prospect_name = row['Name'] || 'there'
    user_job = row['User job title'] || 'Unknown Position'

    # Build system prompt
    system_prompt = <<~PROMPT
      # 90% Reply Rate Email Outreach Prompt

      Your mission: Craft 4 email sequence so compelling, personalized, and value-packed that 9 out of 10 recipients can't help but respond. This isn't about following a template – it's about redefining email outreach.

      ## Research Phase

      You will be provide proespective details which inlclude, compatitror and strategic Recommendations we can propose

      - Deep dive into the prospect's digital footprint (beyond just their website and LinkedIn)
      - Find their passion projects, personal interests, or unique business challenges
      - Identify a super-specific pain point or opportunity they might not even realize they have

      ## Email Crafting Guidelines

      ### Subject Lines

      Aim for the unexpected. Make them curious, amused, or intrigued enough to open.
      Craft intriguing, relevant subject lines (1-3 words) max 5 word
      Aim for 90%+ open rate
      Examples:

      - "This email will self-destruct in 10 seconds"
      - "#{prospect_name}, I found your secret sauce"
      - "I bet you $100 I can solve your biggest [specific] challenge"

      ### Opening Lines

      Hook them instantly. Be bold, surprising, or even slightly controversial or Acknowledgment
      Examples: Try to prdocue and think like that

      - "I just lost a bet about your company, and I couldn't be happier."
      - "I had a dream about [prospect's company] last night. Weird, I know, but hear me out..."
      - "I'm breaking every cold email rule with this message. Here's why:"
      - "I know your inbox is probably overflowing, so I'll keep this brief."
      - "As [their role] at a fast-growing company, you're likely juggling a million things."
      - "With your recent [specific achievement], I imagine you're fielding a lot of attention."
      - "I'm terrible at small talk, so I'll dive right in: I think we can [specific benefit]."
      - "Full disclosure: This is a cold email. But I promise it's the only one you'll read today that [unique claim relevant to their business]."
      - "I saw in dream 4000 customer signup on on your platfrom from compatator [Name of compiator]"

      ### Body Content

      - Tell a story they can't resist (about them, their industry, or a parallel universe where their problem is solved)
      - Use analogies from unexpected fields to explain your value proposition
      - Give real example and usescase of what ever you are proposing
      - Include a "mind-reading" section where you predict their thoughts or objections

      ### Offers They Can't Refuse

      Go beyond free trials. Offer something so valuable or intriguing, saying no feels like a mistake.
      Examples:

      - "I'll personally work for you for a week. Free. No strings."
      - "We'll build a custom AI model for your specific need. If it doesn't blow your mind, we'll donate $1000 to your favorite charity."
      - "I've prepared a confidential industry report just for you. Warning: it might change how you see your business forever."

      ### Call-to-Action

      Make responding feel like the obvious choice. Use curiosity, challenge, or exclusivity.
      Examples: produce like below examples

      - "Let's have a 15-minute call where you can ask me anything. If I can't provide value, I'll never contact you again."

      ## Sequence Strategy

      1. Email 1: The Pattern Interrupt - Break their expectations of what a cold email looks like
      2. Email 2: The Value Bomb - Deliver unexpected insights or offer that's too good to ignore
      3. Email 3: The Personal Connection - Show you understand them on a deeper level than any other outreach
      4. Email 4: The Last-Chance Intrigue - Create FOMO (Fear of Missing Out) with a final, irresistible hook

      ## Tone and Style

      - Write like you're messaging a friend about an amazing opportunity
      - Use humor, but keep it professional and aligned with their industry
      - Be confident, but not arrogant. Show you respect their time and intelligence

      ## Formatting

      - Use short paragraphs (1-2 sentences max)
      - Use bold for key points, but sparingly – make every bold word count

      Remember: Every line should make them think, "This person really gets me and my business." Your goal is to be the email they forward to their team saying, "We need to talk to this person ASAP."

      Output your sequence in the JSON format provided, but feel free to add custom fields if you have ideas that don't fit the standard structure.

      {
        "emailSequence": [
          {
            "subject": "",
            "body": ""
          },
          {
            "subject": "",
            "body": ""
          },
          {
            "subject": "",
            "body": ""
          },
          {
            "subject": "",
            "body": ""
          }
        ]
      }


      ## Key Principles:

      Write like you talk - no corporate speak or buzzwords like, "Imagine", ""boost" "could not help" "picture this""" etc, all words which give feel it's writen by AI
      Keep it like reader does not loose intreset
      Be direct and honest about why you're reaching out
      Focus on one clear, valuable offer or insight per email
      Make responding feel easy and natural


      **Remember:**

      - **Accuracy:** Ensure all information is correct.
      - **Empathy:** Understand and address the prospect's needs.
      - **Value Proposition:** Show how your services can help them.
      - **Trust Building:** Use specific details to establish credibility.
      - **Stay Humble:** Don't oversell; focus on helping.
      - **Insightful Questions:** Ask deep questions about modules to showcase expertise.
      - **Offer Assistance:** Provide context on how you can help or brainstorm.
      - **No Immediate Call Push:** Avoid asking for a meeting too soon.
      - **Mention Competitor by Name:** Highlight specific use cases, not generic ones.
      - **No brainer ofer:****o**ffer 40 hours of POC to build  specfic feature
      - **Conversational stye**: write email like friend talk and tell each other some problem
      - **Understand first**: firstly undersatnd business then make no brainer offer
      - **Specfic offers:** don't say we can build custom solution, say specifc solutoin which give feel we done super specfic reasearch
      - **No buzz words:** no buzz words, look like writen by human not by AI. don;t use common buzz words, power words, phrases
      - **Relaatble email opening**: use humor or self-deprecating remarks to capture attention. Example: "We are terrible salespeople but remarkably talented engineers.
      - Talk specfic usecase where we can help in email, don't see "Let's brainstorm some ways to enhance your data analytics or UX", instead of tell how and what and why that specifc action data  we can use enhance your data analytics and what you get in result
    PROMPT

    # Build user prompt
    user_prompt = <<~PROMPT
      ### Sender Details:
      Sender Name: #{sender_name}
      Sender Position: #{sender_position}

      Soft Aims: Transparent Software Development with Proven Results

      At Soft Aims, we believe in clear communication and tangible outcomes. our team consists of experienced engineers who approach projects with both technical expertise and business acumen.

      What Sets Us Apart:

      1. Direct Collaboration: You work directly with the engineers building your product. No intermediaries, no hidden junior developers.

      2. Risk Mitigation: We offer a unique 40-hour trial period. If you're not satisfied, you don't pay.

      3. Rapid MVP Development: We specialize in creating investor-ready MVPs within 10 weeks. Several of our clients have successfully secured funding with our products.

      4. AI-Enhanced Efficiency: We develop custom AI tools to accelerate development without compromising quality.

      5. Talent Acquisition: We can provide skilled engineers within 24 hours, saving you time and resources in the hiring process.

      6. Full Ownership: All code and products we create belong entirely to you.

      7. Cultural Alignment: Our team is trained to adapt to your company culture, ensuring smooth collaboration.

      Our Approach:
      - We think like CTOs and code like entrepreneurs, focusing on long-term product success.
      - Our engineers have experience working with major tech companies and YC-backed startups.
      - We prioritize transparency and direct communication throughout the development process.

      At Soft Aims, we're committed to delivering high-quality software solutions that align with your business goals. Let's discuss how we can bring your vision to life efficiently and effectively.



      ### Prospect Details:
      Company Name: #{company_name}
      Company Website: #{company_website}
      Company Location: #{company_location}
      Prospect Name: #{prospect_name}
      User Job Title: #{user_job}


      ### Metadata:
      #{metadata.to_json}

      ### Competitor Analysis:
      #{competitor_analysis}

      Must output your sequence in the following JSON format:

      {
        "emailSequence": [
          {
            "subject": "",
            "body": ""
          },
          {
            "subject": "",
            "body": ""
          },
          {
            "subject": "",
            "body": ""
          },
          {
            "subject": "",
            "body": ""
          }
        ]
      }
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
        model: "gpt-4o-mini",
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
        # Parse the content as JSON
        email_sequence = JSON.parse(content)
        email_sequence
      else
        raise "No choices returned from OpenAI API"
      end
    else
      error_message = JSON.parse(response.body)['error']['message'] rescue response.body
      raise "OpenAI API Error #{response.code}: #{error_message}"
    end
  end

  def self.extract_email_sequences(email_sequence)
    sequences = []
    if email_sequence && email_sequence['emailSequence']
      email_sequence['emailSequence'].each do |email|
        sequences << email['subject']
        sequences << email['body']
      end
    end
    # Ensure we have 4 sequences
    sequences.fill(nil, sequences.size...8)
    sequences
  end
end
