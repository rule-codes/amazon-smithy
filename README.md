# amazon-smithy

Not affiliated with or endorsed by Amazon.

Use this package when you read Smithy, the language in which Amazon describes its APIs, or when you generate a client of such an API from its model.

Class: standard.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €2,000 a year.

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

A member of a reply that stands in a header is a header of the reply, and one that is its status gives the reply the range `2XX` beside its own status, so that a generated client gives both. A member that stands in Content-Type is a header of a reply whose body is bytes or absent, and the description gives such a body the type `*/*`; where the protocol already says the type, the member is named and left out.

## Sensitive values

A shape with the trait `smithy.api#sensitive`, such as `SecretStringType` of Secrets Manager, has `"x-sensitive": true` in the description. The types `rule-codes/openapi` writes from it print `hidden` in the place of such a value. A body that is nothing but bytes or text, such as the payload of Lambda's `Invoke`, is no member of a type and is not marked.

## Event streams

An operation whose reply is an event stream, such as Bedrock's `ConverseStream`, has a reply of the type `application/vnd.amazon.eventstream` with the union of its events, from which `rule-codes/openapi` writes a call that gives them one by one. The errors of that union are no events: they join `x-errors`, and the call throws them.

- A profile's `streams` states the event that ends a stream, so that one the vendor closes earlier is cut: `{"end": {"event": "End"}}` for S3's `SelectObjectContent`, `InvokeComplete` for Lambda's `InvokeWithResponseStream` and `metadata` for Bedrock's `ConverseStream`.
- A member beside the stream that stands in a header, and one that is the status, are given by the generated call with `Reply` after its name, before the first event. One that the protocol sends as an event of its own is named and left out.
- An operation whose request is an event stream is named and not read. All of these in Bedrock are streams in both directions (`InvokeModelWithBidirectionalStream`): the request is still being sent while the reply is read, which needs one HTTP/2 connection open both ways and a signature on each message, and the generated client sends a request whole before it reads the reply.

## Addresses

A model states its service's addresses as rules (`smithy.rules#endpointRuleSet`). The reader works them out for the partition `aws` with the region left open, and writes each as a server with a name in `x-name`, from which `rule-codes/openapi` writes a function: `Amazon.STS.origin(region: "eu-west-1")`.

- `origin`, `dualStackOrigin`, `fipsOrigin` and `fipsDualStackOrigin`, where the rules give them.
- One of each for a parameter of the request that the rules put in the host, such as `bucketOrigin(bucket:region:)` of S3. The addresses of the operations are unchanged: S3's still hold the bucket in the path.
- `x-signing-region` states the region a request is signed for where it is not the one asked, as for IAM.

An operation that states a host prefix (`stream-` of CloudWatch Logs' `StartLiveTail`, `{AccountId}.` of S3 Control) has a server of its own: the first address of the service with that prefix, where a member of the request is the header it stands in. `rule-codes/openapi` writes the prefix into the call, so one client serves these operations too, and each request is signed for the host it goes to. The origin of a local stand-in is set with `origin(_:prefix: .omitted)` of `rule-codes/http-client`, which leaves the prefix out.

An operation with a host prefix that the rules send to another host than the service's own has that host as its server, with the name it is signed for as `x-signing-name`: `WriteGetObjectResponse` of S3 goes to `{RequestRoute}.s3-object-lambda.{region}.amazonaws.com` and is signed for `s3-object-lambda`, and the queries of Neptune Analytics go to `{graphIdentifier}.{region}.neptune-graph.amazonaws.com`. The one client serves them: `origin` of `http-client` reads the region from its own host. A client of another form of host, as a FIPS or dual-stack one, refuses these calls.

Addresses of the other partitions (China, GovCloud's own, the isolated regions), of access points and of accounts are not written. A service whose rules give an address only for the parameters its operations state, as Neptune Analytics' control plane, gets the address of those most of its operations state. A model without rules gets one address from its `endpointPrefix`.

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
