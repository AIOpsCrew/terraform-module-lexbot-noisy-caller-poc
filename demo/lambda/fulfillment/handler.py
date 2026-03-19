"""Lex V2 fulfillment Lambda. Echoes back the matched intent and transcript."""

import json
import os
import logging

logger = logging.getLogger()
logger.setLevel(os.environ.get("LOG_LEVEL", "INFO"))

INTENT_RESPONSES = {
    "SalesIntent": "I heard you say you want Sales.",
    "CustomerServiceIntent": "I heard you say you want Customer Service.",
    "PartsDepartmentIntent": "I heard you say you want the Parts Department.",
    "MyAccountIntent": "I heard you say you want My Account.",
    "MaintenanceIntent": "I heard you say you want Maintenance.",
    "LeaseInformationIntent": "I heard you say you want Lease Information.",
}


def build_response(session_attributes, intent_name, message):
    return {
        "sessionState": {
            "sessionAttributes": session_attributes,
            "dialogAction": {"type": "Close"},
            "intent": {"name": intent_name, "state": "Fulfilled"},
        },
        "messages": [{"contentType": "PlainText", "content": message}],
    }


def handler(event, context):
    logger.info(json.dumps(event))

    source = event["invocationSource"]
    intent = event["sessionState"]["intent"]
    intent_name = intent["name"]
    session_attrs = event["sessionState"].get("sessionAttributes", {}) or {}
    transcript = event.get("inputTranscript", "")

    if source == "DialogCodeHook":
        return {
            "sessionState": {
                "sessionAttributes": session_attrs,
                "dialogAction": {"type": "Delegate"},
                "intent": {
                    "name": intent_name,
                    "state": "InProgress",
                    "slots": intent.get("slots", {}),
                },
            }
        }

    if intent_name in INTENT_RESPONSES:
        message = INTENT_RESPONSES[intent_name]
        if transcript:
            message += f' You said: "{transcript}".'
        return build_response(session_attrs, intent_name, message)

    if intent_name == "FallbackIntent":
        message = "I didn't match a specific department."
        if transcript:
            message += f' I heard: "{transcript}".'
        message += " You can say Sales, Customer Service, Parts Department, or My Account."
        return build_response(session_attrs, intent_name, message)

    message = f"Matched intent: {intent_name}."
    if transcript:
        message += f' You said: "{transcript}".'
    return build_response(session_attrs, intent_name, message)
