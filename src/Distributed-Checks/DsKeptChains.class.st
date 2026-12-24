"
I run the chains of DsSparkChains, and between their operations I keep the collection, save it, or cut it in other partitions, at random. The answers must still be those of Spark.

	pool := DsPool new workerCount: 4; keptMemory: 20000; start; yourself.
	(DsKeptChains on: '/tmp/chains.jsonl' in: pool) seed: 7; report

With little memory for kept partitions, as here, they are also thrown out all the time. A chain whose elements have an order is not cut again, because that changes the order.
"
Class {
	#name : 'DsKeptChains',
	#superclass : 'DsSparkChains',
	#instVars : [
		'random',
		'kept'
	],
	#category : 'Distributed-Checks-Queries',
	#package : 'Distributed-Checks',
	#tag : 'Queries'
}

{ #category : 'running' }
DsKeptChains >> answerOf: aChain [

	^ [ super answerOf: aChain ] ensure: [
			  kept do: [ :each | each drop ].
			  kept removeAll ]
]

{ #category : 'running' }
DsKeptChains >> apply: aSelector to: pairs [

	| result |
	result := aSelector isUnary
		          ifTrue: [ pairs perform: aSelector ]
		          ifFalse: [ self perform: aSelector with: pairs ].
	result isKept ifTrue: [
			kept add: result.
			result size ].
	^ result
]

{ #category : 'running' }
DsKeptChains >> between: pairs of: aChain [
	"What is kept is computed at once, so that the next operation reads what is kept."

	| messages |
	messages := #( yourself yourself keep keepInMemory saved ).
	(aChain at: 'isOrdered') ifFalse: [ messages := messages , #( inOtherPartitions: cutByKey: cutByBlock: ) ].
	^ self apply: (messages atRandom: random) to: pairs
]

{ #category : 'partitions' }
DsKeptChains >> cutByBlock: pairs [
	"A few keys together."

	^ pairs partitionedByKey: [ :key | key distributedHash \\ 5 ] into: (random nextIntegerBetween: 1 and: 6)
]

{ #category : 'partitions' }
DsKeptChains >> cutByKey: pairs [

	^ pairs partitionedByKey: (random nextIntegerBetween: 1 and: 12)
]

{ #category : 'partitions' }
DsKeptChains >> inOtherPartitions: pairs [

	^ pairs inPartitions: (random nextIntegerBetween: 1 and: 12)
]

{ #category : 'initialization' }
DsKeptChains >> initialize [

	super initialize.
	kept := OrderedCollection new.
	self seed: 1
]

{ #category : 'accessing' }
DsKeptChains >> seed: anInteger [

	random := Random seed: anInteger
]
