import json
import os
import logging

logger = logging.getLogger()
logger.setLevel(os.environ.get("LOG_LEVEL", "INFO"))

MAX_RETRY_ATTEMPTS = int(os.environ.get('MAX_RETRY_ATTEMPTS', 3))


def build_response(session_attributes, intent_name, dialog_type, intent_state, message=None, slots=None, slot_to_elicit=None):
    resp = {
        'sessionState': {
            'sessionAttributes': session_attributes,
            'dialogAction': {'type': dialog_type},
            'intent': {
                'name': intent_name,
                'state': intent_state,
            }
        }
    }
    if slots is not None:
        resp['sessionState']['intent']['slots'] = slots
    if slot_to_elicit:
        resp['sessionState']['dialogAction']['slotToElicit'] = slot_to_elicit
    if message:
        resp['messages'] = [{'contentType': 'PlainText', 'content': message}]
    return resp


def handler(event, context):
    logger.info(json.dumps(event))

    source = event['invocationSource']
    intent = event['sessionState']['intent']
    intent_name = intent['name']
    slots = intent.get('slots', {})
    session_attrs = event['sessionState'].get('sessionAttributes', {}) or {}

    # DialogCodeHook — validate and delegate back to Lex
    if source == 'DialogCodeHook':
        if intent_name == 'AccountLookup':
            return handle_account_lookup_dialog(intent_name, slots, session_attrs)
        # All other intents: just delegate back to Lex
        return build_response(session_attrs, intent_name, 'Delegate', 'InProgress', slots=slots)

    # FulfillmentCodeHook — intent is ready, return final response
    if source == 'FulfillmentCodeHook':
        if intent_name == 'GreetingIntent':
            return build_response(session_attrs, intent_name, 'Close', 'Fulfilled',
                                  message="Hello! How can I help you today?")
        elif intent_name == 'AccountLookup':
            return build_response(session_attrs, intent_name, 'Close', 'Fulfilled',
                                  message="Thank you, I've found your account.")
        elif intent_name == 'TransferToAgent':
            return build_response(session_attrs, intent_name, 'Close', 'Fulfilled',
                                  message="Connecting you to an agent now.")
        elif intent_name == 'EndCallIntent':
            return build_response(session_attrs, intent_name, 'Close', 'Fulfilled',
                                  message="Goodbye.")
        elif intent_name == 'FallbackIntent':
            count = int(session_attrs.get('fallbackCount', 0)) + 1
            session_attrs['fallbackCount'] = str(count)
            if count >= 2:
                return build_response(session_attrs, 'TransferToAgent', 'Close', 'Fulfilled',
                                      message="I'm having trouble understanding. Connecting you to an agent.")
            return build_response(session_attrs, intent_name, 'ElicitIntent', 'Fulfilled',
                                  message="I didn't understand that. Could you try again?")
        else:
            return build_response(session_attrs, intent_name, 'Close', 'Fulfilled',
                                  message="Thanks!")

    return build_response(session_attrs, intent_name, 'Delegate', 'InProgress', slots=slots)


def handle_account_lookup_dialog(intent_name, slots, session_attrs):
    retry_count = int(session_attrs.get('retryCount', 0))

    # Check AccountNumber
    acct = slots.get('AccountNumber')
    if acct and acct.get('value'):
        val = acct['value'].get('interpretedValue', '')
        if not (val.isdigit() and 6 <= len(val) <= 10):
            retry_count += 1
            session_attrs['retryCount'] = str(retry_count)
            if retry_count >= MAX_RETRY_ATTEMPTS:
                return build_response(session_attrs, 'TransferToAgent', 'Close', 'Fulfilled',
                                      message="I can't validate your account number. Connecting you to an agent.")
            return build_response(session_attrs, intent_name, 'ElicitSlot', 'InProgress',
                                  slot_to_elicit='AccountNumber',
                                  message=f"That doesn't look right. Please say your account number (6-10 digits).")

    # Check IssueType
    issue = slots.get('IssueType')
    if issue and issue.get('value'):
        val = issue['value'].get('interpretedValue', '')
        if val.lower() not in ('billing', 'technical', 'general'):
            retry_count += 1
            session_attrs['retryCount'] = str(retry_count)
            if retry_count >= MAX_RETRY_ATTEMPTS:
                return build_response(session_attrs, 'TransferToAgent', 'Close', 'Fulfilled',
                                      message="I can't understand the issue type. Connecting you to an agent.")
            return build_response(session_attrs, intent_name, 'ElicitSlot', 'InProgress',
                                  slot_to_elicit='IssueType',
                                  message="Please say billing, technical, or general.")

    return build_response(session_attrs, intent_name, 'Delegate', 'InProgress', slots=slots)
