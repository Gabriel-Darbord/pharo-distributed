"
I am a job for Hadoop Streaming. Hadoop cuts the input, starts an image for each piece, sorts what the mappers write by key, and gives it to the images that reduce.

A job is a subclass of mine that defines #map:do: and #reduce:values:do:. DsWordCount is one. Hadoop starts it with the command that DsStreamingCommand describes:

	pharo --headless my.image hadoop-streaming map DsWordCount
	pharo --headless my.image hadoop-streaming reduce DsWordCount

A job can be tried in the image, without Hadoop:

	DsWordCount new resultOf: #( 'to be or' 'not to be' )

Between the two steps everything is text: a key and a value are written as #asString gives them, with a tab between them.
"
Class {
	#name : 'DsStreamingJob',
	#superclass : 'Object',
	#category : 'Distributed-Hadoop-Streaming',
	#package : 'Distributed-Hadoop',
	#tag : 'Streaming'
}

{ #category : 'private' }
DsStreamingJob >> keyOf: aLine [

	^ aLine copyUpTo: Character tab
]

{ #category : 'operations' }
DsStreamingJob >> map: aString do: aBlock [
	"Give the block a key and a value, as often as wanted, for this line of the input."

	self subclassResponsibility
]

{ #category : 'execution' }
DsStreamingJob >> mapFrom: aBinaryStream to: anotherStream [

	| write |
	write := self writerOn: anotherStream.
	(DsLineStream on: aBinaryStream) do: [ :line | self map: line do: write ]
]

{ #category : 'operations' }
DsStreamingJob >> reduce: aString values: aStream do: aBlock [
	"Give the block a key and a value, as often as wanted, for a key and the stream of its values, which are strings."

	self subclassResponsibility
]

{ #category : 'execution' }
DsStreamingJob >> reduceFrom: aBinaryStream to: anotherStream [

	| write values |
	write := self writerOn: anotherStream.
	values := DsKeyValues on: (DsLineStream on: aBinaryStream).
	[ values nextKey ] whileTrue: [ self reduce: values key values: values do: write ]
]

{ #category : 'execution' }
DsStreamingJob >> resultOf: aCollection [
	"Answer the lines that the job writes for these lines. Hadoop is not used."

	| mapped sorted reduced |
	mapped := ByteArray streamContents: [ :stream | self mapFrom: (String lf join: aCollection) utf8Encoded readStream to: stream ].
	sorted := (DsLineStream on: mapped readStream) upToEnd asArray sort: [ :one :other | (self keyOf: one) <= (self keyOf: other) ].
	reduced := ByteArray streamContents: [ :stream | self reduceFrom: (String lf join: sorted) utf8Encoded readStream to: stream ].
	^ (DsLineStream on: reduced readStream) upToEnd asArray
]

{ #category : 'private' }
DsStreamingJob >> textOf: anObject without: someCharacters [
	"Hadoop would cut the line at another place."

	| text |
	text := anObject asString.
	(text includesAny: someCharacters) ifTrue: [
		DsError signal: 'A key has no tab and no end of line, and a value no end of line: ' , text printString ].
	^ text
]

{ #category : 'private' }
DsStreamingJob >> writerOn: aBinaryStream [
	"Answer a block that writes a key and a value as a line."

	| separators |
	separators := String with: Character tab with: Character lf.
	^ [ :key :value |
		  aBinaryStream
			  nextPutAll: (self textOf: key without: separators) utf8Encoded;
			  nextPut: 9;
			  nextPutAll: (self textOf: value without: String lf) utf8Encoded;
			  nextPut: 10 ]
]
