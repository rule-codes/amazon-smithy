# amazon-smithy

Use this package when you read Smithy, the language in which Amazon describes its APIs, or when you generate a client of such an API from its model.

Class: standard.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/amazon-smithy", branch: "main")`
- `.product(name: "Amazon Smithy", package: "amazon-smithy")`
- `.product(name: "Amazon Smithy OpenAPI", package: "amazon-smithy")`, which needs `traits: ["OpenAPI"]` on the `.package` line
- `.product(name: "Amazon Smithy Command", package: "amazon-smithy")`, which needs `traits: ["Command"]`

## Products

- `Amazon Smithy` (library), a Smithy model read as values, with its mixins and applied traits resolved
- `Amazon Smithy OpenAPI` (library), a service of a model as one OpenAPI description, which `rule-codes/openapi` writes a client from
- `Amazon Smithy Command` (library), the command `Amazon.Smithy.Command.main()`, which writes that description from a model in JSON

## Traits

- `OpenAPI`
- `Command`

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Editions

Reads the JSON form of Smithy 2.0. Models in Smithy's own notation (`.smithy`) are not read.

## Protocols

The description states the protocol the service uses in `x-protocol`.

- `restJson1`: each operation at its own method and address. A date that opens an address is sent, and left out of the operation's place in the client.
- `awsJson1_0` and `awsJson1_1`: every operation is a POST to `/` with its name in the header `X-Amz-Target`. The description gives each the address `/#X-Amz-Target=<service>.<operation>`, and the client a call by the operation's name, such as `dynamodb.getItem(key:tableName:)`.
- `restXml`: as `restJson1`, with bodies and replies in XML. The XML traits (`xmlName`, `xmlAttribute`, `xmlFlattened`, `xmlNamespace`) and S3's unwrapped output become the `xml` object of each schema.
- `awsQuery`: every operation is a POST to `/` with a form that holds `Action` and `Version`, and a reply in XML. The description gives each the address `/?Action=<operation>&Version=<version>`, and the client a call by the operation's name.
- `ec2Query` and `rpcv2Cbor`: not read; each operation is named with its protocol.

An operation with an event stream is named and left out. A member of a reply that stands in a header is a header of the reply, and one that is its status gives the reply the range `2XX` beside its own status, so that a generated client gives both. A member that stands in Content-Type is named and left out.

## Interface

### Amazon_Smithy

- `Amazon.Smithy` (enum)
- `Amazon.Smithy.Document` (struct)
- `Amazon.Smithy.Error` (enum)
- `Amazon.Smithy.ID` (struct)
- `Amazon.Smithy.Member` (struct)
- `Amazon.Smithy.Operation` (struct)
- `Amazon.Smithy.Protocol` (enum)
- `Amazon.Smithy.Resource` (struct)
- `Amazon.Smithy.Service` (struct)
- `Amazon.Smithy.Shape` (struct)
- `Amazon.Smithy.Shape.Kind` (enum)
- `Amazon.Smithy.Shape.Simple` (enum)
- `Amazon.Smithy.Traits` (struct)

### Amazon_Smithy_OpenAPI

- `Amazon.Smithy.Reading` (struct)
- `Amazon.Smithy.Reading.Error` (enum)
- `Amazon.Smithy.Reading.Unread` (struct)
- `Amazon.Smithy.Reading.Unread.Reason` (enum)

### Amazon_Smithy_Command

- `Amazon.Smithy.Command` (struct)
- `Amazon.Smithy.Command.Error` (enum)
