"
I count how often each word is in a text. I am the example of a job for Hadoop Streaming.

	DsWordCount new resultOf: #( 'to be or' 'not to be' )
"
Class {
	#name : 'DsWordCount',
	#superclass : 'DsStreamingJob',
	#category : 'Distributed-Hadoop-Streaming',
	#package : 'Distributed-Hadoop',
	#tag : 'Streaming'
}

{ #category : 'operations' }
DsWordCount >> map: aString do: aBlock [

	(aString substrings: ' ') do: [ :word | aBlock value: word value: 1 ]
]

{ #category : 'operations' }
DsWordCount >> reduce: aString values: aStream do: aBlock [

	| count |
	count := 0.
	aStream do: [ :each | count := count + each asInteger ].
	aBlock value: aString value: count
]
