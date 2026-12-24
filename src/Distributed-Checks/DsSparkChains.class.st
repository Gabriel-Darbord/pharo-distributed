"
I run random chains of operations and compare what comes out with what PySpark answered.

The script `checks/spark_chains.py` makes the chains and the random data from a seed, runs them, and writes them to a file with the answers. The order of the elements counts when a chain sorts them and keeps the order afterwards, as Spark promises it then.

```smalltalk
DsPool workers: 4 do: [ :pool |
	(DsSparkChains on: '/tmp/chains.jsonl' in: pool) report ]
```

Each operation of the script has a method of the same name here, with the collection, the other collection and a number.
"
Class {
	#name : 'DsSparkChains',
	#superclass : 'Object',
	#instVars : [
		'pool',
		'file',
		'differences',
		'count'
	],
	#category : 'Distributed-Checks-Queries',
	#package : 'Distributed-Checks',
	#tag : 'Queries'
}

{ #category : 'comparing' }
DsSparkChains class >> is: aValue atMost: anotherValue [
	"The order of Python: arrays element by element, strings by the codes of their characters."

	aValue isArray ifTrue: [
			aValue with: anotherValue do: [ :one :other | one = other ifFalse: [ ^ self is: one atMost: other ] ].
			^ true ].
	aValue isString ifTrue: [
			1 to: (aValue size min: anotherValue size) do: [ :index |
					| one other |
					one := aValue at: index.
					other := anotherValue at: index.
					one = other ifFalse: [ ^ one < other ] ].
			^ aValue size <= anotherValue size ].
	^ aValue <= anotherValue
]

{ #category : 'comparing' }
DsSparkChains class >> isPair: aPair atMost: anotherPair [

	^ aPair key = anotherPair key
		  ifTrue: [ aPair value <= anotherPair value ]
		  ifFalse: [ self is: aPair key atMost: anotherPair key ]
]

{ #category : 'instance creation' }
DsSparkChains class >> on: aFile in: aPool [

	^ self new
		  setFile: aFile asFileReference pool: aPool;
		  yourself
]

{ #category : 'operations' }
DsSparkChains >> addToValue: pairs with: others argument: anInteger [

	^ pairs collect: [ :each | each key -> (each value + anInteger) ]
]

{ #category : 'running' }
DsSparkChains >> answerOf: aChain [
	"Compute the chain, and answer what JSON can hold of the result."

	| pairs others action argument |
	pairs := self collectionFrom: (aChain at: 'data').
	others := self collectionFrom: (aChain at: 'other').
	(aChain at: 'operations') do: [ :each |
			pairs := self
				         perform: (each first , ':with:argument:') asSymbol
				         with: pairs
				         with: others
				         with: each second.
			pairs := self between: pairs of: aChain ].
	action := (aChain at: 'action') first.
	argument := (aChain at: 'action') second.
	action = 'count' ifTrue: [ ^ pairs size ].
	action = 'isEmpty' ifTrue: [ ^ pairs isEmpty ].
	action = 'sumOfValues' ifTrue: [ ^ pairs values sum ].
	action = 'reduce' ifTrue: [ ^ pairs values reduce: [ :a :b | a max: b ] ifEmpty: [ (10 raisedTo: 30) negated ] ].
	action = 'aggregate' ifTrue: [
			^ pairs values
				  inject: #( 0 0 )
				  into: [ :state :each |
						  {
							  (state first + each).
							  (state second + 1) } ]
				  combine: [ :a :b |
						  {
							  (a first + b first).
							  (a second + b second) } ] ].
	^ (action = 'take'
		   ifTrue: [ pairs first: argument ]
		   ifFalse: [ pairs asArray ]) collect: [ :each |
			  {
				  each key.
				  each value } ]
]

{ #category : 'running' }
DsSparkChains >> between: pairs of: aChain [
	"Answer what the next operation of the chain gets."

	^ pairs
]

{ #category : 'running' }
DsSparkChains >> check: aLine [
	"Keep the chain when the answer is not that of Spark."

	| chain answer expected |
	chain := STONJSON fromString: aLine.
	count := count + 1.
	answer := [ self answerOf: chain ]
		          on: Error
		          do: [ :error | error description ].
	expected := chain at: 'answer'.
	((chain at: 'isOrdered') not and: [ (chain at: 'action') first = 'collect' and: [ answer isArray ] ]) ifTrue: [
			answer := answer asBag.
			expected := expected asBag ].
	answer = expected ifFalse: [
			differences add: {
					count.
					chain.
					answer } ]
]

{ #category : 'operations' }
DsSparkChains >> cogroup: pairs with: others argument: anInteger [

	^ (pairs cogroup: others) collect: [ :each |
			  each key
			  -> ((each value first inject: 0 into: [ :a :b | a + b ]) * 7 + (each value second inject: 0 into: [ :a :b | a + b ])
				   + each value second size) ]
]

{ #category : 'running' }
DsSparkChains >> collectionFrom: aDictionary [

	^ pool partition: ((aDictionary at: 'pairs') collect: [ :each | each first -> each second ]) into: (aDictionary at: 'partitions')
]

{ #category : 'operations' }
DsSparkChains >> countByKey: pairs with: others argument: anInteger [

	^ pairs injectByKey: 0 into: [ :sum :each | sum + 1 ] combine: [ :a :b | a + b ]
]

{ #category : 'running' }
DsSparkChains >> differences [
	"Answer, for each chain that did not give what Spark gave, its number, the chain, and what came."

	^ differences
]

{ #category : 'operations' }
DsSparkChains >> distinct: pairs with: others argument: anInteger [

	^ pairs distinct
]

{ #category : 'operations' }
DsSparkChains >> fullJoin: pairs with: others argument: anInteger [

	^ (pairs fullJoin: others) collect: [ :each |
		  each key -> ((each value first ifNil: [ 0 ]) * 7 + (each value second ifNil: [ 0 ])) ]
]

{ #category : 'operations' }
DsSparkChains >> groupByKey: pairs with: others argument: anInteger [

	^ pairs groupByKey collect: [ :each | each key -> (each value sum * 1000 + each value size) ]
]

{ #category : 'operations' }
DsSparkChains >> groupBySign: pairs with: others argument: anInteger [

	^ (pairs groupBy: [ :each | each value > 0 ]) collect: [ :each | each key asBit -> (each value sum: [ :pair | pair value ]) ]
]

{ #category : 'operations' }
DsSparkChains >> join: pairs with: others argument: anInteger [

	^ (pairs join: others) collect: [ :each | each key -> (each value first * 7 + each value second) ]
]

{ #category : 'operations' }
DsSparkChains >> joinItself: pairs with: others argument: anInteger [

	^ self join: pairs with: pairs argument: anInteger
]

{ #category : 'operations' }
DsSparkChains >> leftJoin: pairs with: others argument: anInteger [

	^ (pairs leftJoin: others) collect: [ :each | each key -> (each value first * 7 + (each value second ifNil: [ 0 ])) ]
]

{ #category : 'operations' }
DsSparkChains >> maxByKey: pairs with: others argument: anInteger [

	^ pairs reduceByKey: [ :a :b | a max: b ]
]

{ #category : 'operations' }
DsSparkChains >> partitionPassed: pairs with: others argument: anInteger [

	^ pairs collectPartitions: [ :all | all select: [ :each | each value > anInteger ] ]
]

{ #category : 'operations' }
DsSparkChains >> rejectAll: pairs with: others argument: anInteger [

	^ pairs reject: [ :each | true ]
]

{ #category : 'operations' }
DsSparkChains >> repeat: pairs with: others argument: anInteger [

	^ pairs flatCollect: [ :each | Array new: each value \\ 3 withAll: each ]
]

{ #category : 'running' }
DsSparkChains >> report [

	self run.
	^ String streamContents: [ :stream |
			  stream
				  print: count;
				  nextPutAll: ' chains, ';
				  print: differences size;
				  nextPutAll: ' that differ';
				  cr.
			  differences do: [ :each |
					  stream
						  print: each first;
						  nextPutAll: ': ';
						  print: (each second at: 'operations');
						  space;
						  print: (each second at: 'action');
						  nextPutAll: ' gave ';
						  nextPutAll: (each third printString contractTo: 300);
						  cr ] ]
]

{ #category : 'operations' }
DsSparkChains >> rightJoin: pairs with: others argument: anInteger [

	^ (pairs rightJoin: others) collect: [ :each | each key -> ((each value first ifNil: [ 0 ]) * 7 + each value second) ]
]

{ #category : 'running' }
DsSparkChains >> run [

	file readStreamDo: [ :stream | [ stream atEnd ] whileFalse: [ self check: stream nextLine ] ]
]

{ #category : 'operations' }
DsSparkChains >> selectModulo: pairs with: others argument: anInteger [

	^ pairs select: [ :each | each value \\ (anInteger + 1) = 0 ]
]

{ #category : 'running' }
DsSparkChains >> setFile: aFileReference pool: aPool [

	file := aFileReference.
	pool := aPool.
	differences := OrderedCollection new.
	count := 0
]

{ #category : 'operations' }
DsSparkChains >> sort: pairs with: others argument: anInteger [

	^ pairs sorted: [ :a :b | DsSparkChains isPair: a atMost: b ]
]

{ #category : 'operations' }
DsSparkChains >> sortDescending: pairs with: others argument: anInteger [

	^ pairs sorted: [ :a :b | DsSparkChains isPair: b atMost: a ]
]

{ #category : 'operations' }
DsSparkChains >> sumByKey: pairs with: others argument: anInteger [

	^ pairs reduceByKey: [ :a :b | a + b ]
]

{ #category : 'operations' }
DsSparkChains >> swapSign: pairs with: others argument: anInteger [

	^ pairs collectValues: [ :value | value negated ]
]

{ #category : 'operations' }
DsSparkChains >> union: pairs with: others argument: anInteger [

	^ pairs , others
]

{ #category : 'operations' }
DsSparkChains >> unionItself: pairs with: others argument: anInteger [

	^ pairs , pairs
]

{ #category : 'operations' }
DsSparkChains >> valueToKey: pairs with: others argument: anInteger [

	^ pairs collect: [ :each | each value \\ (anInteger + 1) -> each value ]
]
