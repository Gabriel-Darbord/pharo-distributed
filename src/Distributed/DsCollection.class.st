"
I am a collection in partitions, which the workers of a pool compute. I hold no element: I know how to get them.

	pool := DsPool workers: 4.
	lines := pool linesOf: 'book.txt' asFileReference.
	counts := ((lines flatCollect: [ :line | line substrings ])
		collect: [ :word | word -> 1 ])
		reduceByKey: [ :a :b | a + b ].
	(counts sorted: [ :a :b | a value >= b value ]) first: 10.
	pool stop

The messages that answer another one of me do nothing yet: #collect:, #select:, #flatCollect:, #reduceByKey:, #groupByKey, #join:, #sorted:, #distinct, #, and others. Those that answer something else compute: #asArray, #size, #reduce:, #inject:into:combine:, #first:, #writeLinesTo:. Each of them computes from the beginning, or from what a collection before me keeps. #keep asks for that.

Pairs are associations, a key and a value. #plan shows what would be done.

My elements have no order, unless they are sorted or come from a source without an exchange.
"
Class {
	#name : 'DsCollection',
	#superclass : 'Object',
	#instVars : [
		'pool',
		'node'
	],
	#category : 'Distributed-Collections',
	#package : 'Distributed',
	#tag : 'Collections'
}

{ #category : 'instance creation' }
DsCollection class >> pool: aPool node: aNode [

	^ self new
		  setPool: aPool node: aNode;
		  yourself
]

{ #category : 'copying' }
DsCollection >> , aCollection [
	"Answer the elements of both. The other one must be of the same pool."

	^ self class pool: pool node: (DsUnion of: {
				   node.
				   (self nodeOf: aCollection) })
]

{ #category : 'converting' }
DsCollection >> asArray [
	"Compute and answer all the elements. They must fit in the memory of this image."

	^ Array streamContents: [ :stream | self partitionValues do: [ :each | stream nextPutAll: each ] ]
]

{ #category : 'converting' }
DsCollection >> asBag [

	^ self asArray asBag
]

{ #category : 'converting' }
DsCollection >> asDictionary [
	"My elements are pairs. When a key comes twice, one of its values is kept."

	| result |
	result := Dictionary new.
	self partitionValues do: [ :pairs | pairs do: [ :each | result at: each key put: each value ] ].
	^ result
]

{ #category : 'converting' }
DsCollection >> asOrderedCollection [

	^ self asArray asOrderedCollection
]

{ #category : 'converting' }
DsCollection >> asSet [

	^ self asArray asSet
]

{ #category : 'private' }
DsCollection >> checkPartitionCount: anInteger [

	anInteger > 0 ifFalse: [ DsError signal: 'A collection has at least one partition' ]
]

{ #category : 'by key' }
DsCollection >> cogroup: aCollection [
	"Both hold pairs. Answer key -> { the values here. the values there } for each key of one or the other."

	^ ((self collect: [ :each |
			    each key -> {
				    1.
				    each value } ]) , (aCollection collect: [ :each |
			    each key -> {
				    2.
				    each value } ])) groupByKey collect: [ :each |
			  each key -> {
				  (each value select: [ :value | value first = 1 ] thenCollect: [ :value | value second ]).
				  (each value select: [ :value | value first = 2 ] thenCollect: [ :value | value second ]) } ]
]

{ #category : 'enumerating' }
DsCollection >> collect: aBlock [

	^ self with: (DsCollectStep selector: #collect: block: aBlock)
]

{ #category : 'enumerating' }
DsCollection >> collectPartitions: aBlock [
	"The block gets an OrderedCollection with all the elements of a partition, and answers a collection of new ones. For work that is worth preparing once for many elements. A partition must fit in the memory of a worker."

	^ self with: (DsPartitionStep selector: #collectPartitions: block: aBlock)
]

{ #category : 'by key' }
DsCollection >> collectValues: aBlock [
	"My elements are pairs. The keys stay, and each pair stays in the partition of its key."

	^ self with: (DsCollectValuesStep selector: #collectValues: block: aBlock)
]

{ #category : 'computing' }
DsCollection >> count: aBlock [

	^ (self select: aBlock) size
]

{ #category : 'private' }
DsCollection >> cutFor: nodes [
	"Answer the cut that a join of the nodes takes from one of them, or nil when both had better move: when none is cut, or in so few partitions that they may be too large."

	| cuts best |
	cuts := nodes collect: [ :each | each cut ] thenSelect: [ :each | each isNotNil ].
	cuts ifEmpty: [ ^ nil ].
	best := cuts detectMax: [ :each | each partitionCount ].
	^ best partitionCount * 2 >= (self partitionsAfter: nodes) ifTrue: [ best ]
]

{ #category : 'enumerating' }
DsCollection >> distinct [
	"Answer each of my elements once. They are compared with #=, and must understand #distributedHash."

	^ ((self collect: [ :each | each -> true ]) exchange: 'distinct' combiner: (DsReducer block: [ :a :b | a ])) collect: [ :each |
		  each key ]
]

{ #category : 'keeping' }
DsCollection >> drop [
	"Keep nothing of me from now on. I can still be computed."

	self kept drop
]

{ #category : 'private' }
DsCollection >> exchange: aString combiner: aCombiner [
	"Nothing moves when the pairs of a key are together already."

	| count |
	node cut ifNotNil: [ ^ self with: (DsGroupStep label: aString combiner: aCombiner) ].
	count := self partitionsAfter: { node }.
	^ self class pool: pool node: ((DsExchange
			    label: aString
			    inputs: { node }
			    output: (DsHashOutput partitions: count combiner: aCombiner)
			    reader: (DsGroupReader combiner: aCombiner)
			    partitions: count)
			   cut: (DsCut partitions: count);
			   yourself)
]

{ #category : 'computing' }
DsCollection >> first [

	^ (self first: 1) ifEmpty: [ CollectionIsEmpty signalWith: self ] ifNotEmpty: [ :found | found first ]
]

{ #category : 'computing' }
DsCollection >> first: anInteger [
	"Answer at most this many elements, in an array. Without a sort they are some of mine, not always the same. The partitions are computed one after the other, then more at once, until there are enough elements."

	| job |
	anInteger = 0 ifTrue: [ ^ #(  ) ].
	job := self jobFor: (DsGather new
			        limit: anInteger;
			        yourself).
	^ job execute: [
			  | found start width count |
			  found := OrderedCollection new.
			  start := 1.
			  width := 1.
			  count := job pieceCount.
			  [ found size < anInteger and: [ start <= count ] ] whileTrue: [
					  | stop |
					  stop := start + width - 1 min: count.
					  (job valuesFrom: start to: stop) do: [ :each | found addAll: each ].
					  start := stop + 1.
					  width := width * 4 ].
			  found asArray first: (anInteger min: found size) ]
]

{ #category : 'enumerating' }
DsCollection >> flatCollect: aBlock [
	"The block answers a collection. Answer the elements of all these collections."

	^ self with: (DsFlatCollectStep selector: #flatCollect: block: aBlock)
]

{ #category : 'by key' }
DsCollection >> fullJoin: aCollection [
	"As #join:, with the pairs of both sides that have no match: nil is at the place of the missing value."

	^ self join: aCollection as: 'fullJoin:' reader: (DsJoinReader keepsLeft: true keepsRight: true)
]

{ #category : 'by key' }
DsCollection >> groupBy: aBlock [
	"Answer what the block answers -> an array of the elements for which it did. When the groups are only to be counted or summed, #reduceByKey: moves much less."

	| function |
	function := aBlock distributedFunction.
	^ (self collect: [ :each | (function value: each) -> each ]) groupByKey
]

{ #category : 'by key' }
DsCollection >> groupByKey [
	"My elements are pairs. Answer key -> an array of its values. The values of one key must fit in the memory of a worker."

	^ self exchange: 'groupByKey' combiner: DsGrouper new
]

{ #category : 'partitions' }
DsCollection >> inPartitions: anInteger [
	"Answer my elements in more or fewer partitions. For fewer of them, neighbours are put together and nothing moves. For more of them, the elements are spread evenly, which moves them: one after the other when they come from a source in the same order each time, and otherwise by their #distributedHash, which puts equal elements together."

	| count |
	self checkPartitionCount: anInteger.
	count := node partitionCount.
	anInteger = count ifTrue: [ ^ self ].
	anInteger < count ifTrue: [ ^ self class pool: pool node: (DsGatherNode input: node partitions: anInteger) ].
	^ self class pool: pool node: (DsExchange
			   label: 'spread'
			   inputs: { node }
			   output: (DsSpreadOutput partitions: anInteger hasFixedOrder: node hasFixedOrder)
			   reader: DsPartsReader new
			   partitions: anInteger)
]

{ #category : 'computing' }
DsCollection >> inject: anObject into: aBlock combine: anotherBlock [
	"Each partition begins with a copy of the object and gives it to the block with each element, as #inject:into: does. The second block makes one value of two that the first one made. The object must be neutral for it."

	| values |
	values := (self jobFor: (DsFold zero: anObject adding: aBlock)) run.
	^ values inject: anObject copy into: [ :result :each | anotherBlock value: result value: each first ]
]

{ #category : 'by key' }
DsCollection >> injectByKey: anObject into: aBlock combine: anotherBlock [
	"My elements are pairs. For each key, begin with a copy of the object and give it to the first block with each value. The second block makes one of two that different partitions made."

	^ self
		  exchange: 'injectByKey: into: ' , aBlock distributedLabel
		  combiner: (DsFolder zero: anObject adding: aBlock merging: anotherBlock)
]

{ #category : 'inspector' }
DsCollection >> inspectionPlan: aBuilder [
	"The elements are not shown: that would run a job."

	<inspectorPresentationOrder: 0 title: 'Plan'>
	^ aBuilder newText
		  text: self plan;
		  beNotEditable;
		  yourself
]

{ #category : 'testing' }
DsCollection >> isEmpty [

	^ (self first: 1) isEmpty
]

{ #category : 'keeping' }
DsCollection >> isKept [
	"Whether my partitions stay when they were computed."

	^ node kept isNotNil and: [ node kept isDropped not ]
]

{ #category : 'private' }
DsCollection >> jobFor: anOutput [

	^ DsJob pool: pool node: node output: anOutput
]

{ #category : 'by key' }
DsCollection >> join: aCollection [
	"Both hold pairs. Answer key -> { my value. the other value } for each couple of pairs with the same key. The other collection should be the smaller one: it is the one held in memory."

	^ self join: aCollection as: 'join:' reader: (DsJoinReader keepsLeft: false keepsRight: false)
]

{ #category : 'private' }
DsCollection >> join: aCollection as: aString reader: aReader [

	| nodes count |
	nodes := {
		         node.
		         (self nodeOf: aCollection) }.
	(self cutFor: nodes) ifNotNil: [ :cut |
			^ self class pool: pool node: (DsJoinNode
					   label: aString
					   left: (nodes first cutBy: cut)
					   right: (nodes second cutBy: cut)
					   reader: aReader) ].
	count := self partitionsAfter: nodes.
	^ self class pool: pool node: ((DsExchange
			    label: aString
			    inputs: nodes
			    output: (DsHashOutput partitions: count combiner: nil)
			    reader: aReader
			    partitions: count)
			   cut: (DsCut partitions: count);
			   yourself)
]

{ #category : 'keeping' }
DsCollection >> keep [
	"Answer a collection with my elements, whose partitions stay in the memory of the workers that compute them. The first job that needs a partition computes it, the later ones read it. What has no room in the memory goes to a file of the worker. See DsPool>>#keptMemory:.
	That ends with #drop, when nobody holds the collection any more, or with the pool."

	^ self keepOnDisk: true
]

{ #category : 'keeping' }
DsCollection >> keepInMemory [
	"As #keep, but what has no room in the memory is computed again each time."

	^ self keepOnDisk: false
]

{ #category : 'private' }
DsCollection >> keepOnDisk: aBoolean [

	| kept |
	kept := DsKept pool: pool label: node label goesToDisk: aBoolean.
	pool addKept: kept.
	^ self class pool: pool node: (DsKeptNode input: node kept: kept)
]

{ #category : 'keeping' }
DsCollection >> kept [
	"What is known of my partitions that are kept: a DsKept."

	^ node kept ifNil: [ DsError signal: 'This collection was not asked to keep its partitions. What #keep answers was' ]
]

{ #category : 'by key' }
DsCollection >> keys [

	^ self collect: [ :each | each key ]
]

{ #category : 'by key' }
DsCollection >> leftJoin: aCollection [
	"As #join:, with my pairs that have no match too: key -> { my value. nil }."

	^ self join: aCollection as: 'leftJoin:' reader: (DsJoinReader keepsLeft: true keepsRight: false)
]

{ #category : 'computing' }
DsCollection >> max [

	^ self reduce: [ :a :b | a max: b ]
]

{ #category : 'computing' }
DsCollection >> min [

	^ self reduce: [ :a :b | a min: b ]
]

{ #category : 'accessing' }
DsCollection >> node [

	^ node
]

{ #category : 'private' }
DsCollection >> nodeOf: aCollection [

	aCollection pool == pool ifFalse: [ DsError signal: 'The two collections are of different pools' ].
	^ aCollection node
]

{ #category : 'accessing' }
DsCollection >> partitionCount [
	"In how many partitions I am, at most."

	^ node partitionCount
]

{ #category : 'private' }
DsCollection >> partitionValues [
	"Answer an array for each partition, in their order."

	^ (self jobFor: DsGather new) run
]

{ #category : 'partitions' }
DsCollection >> partitionedBy: aBlock into: anInteger [
	"The block gets an element and answers an integer. Those with the same number, modulo the count of partitions, come together."

	self checkPartitionCount: anInteger.
	^ self class pool: pool node: (DsExchange
			   label: 'by ' , aBlock distributedLabel
			   inputs: { node }
			   output: (DsBlockOutput partitions: anInteger function: aBlock distributedFunction usesKey: false)
			   reader: DsPartsReader new
			   partitions: anInteger)
]

{ #category : 'partitions' }
DsCollection >> partitionedByKey [
	"My elements are pairs. Answer them with all the pairs of a key in one partition. What comes after by key then moves nothing: #reduceByKey:, #groupByKey, #injectByKey:into:combine:, and a join with a collection that is cut in the same way. That pays when the result is kept and used several times."

	node cut ifNil: [ ^ self partitionedByKey: (self partitionsAfter: { node }) ].
	^ node hasCurrentCut
		  ifTrue: [ self ]
		  ifFalse: [ self class pool: pool node: node withCurrentCut ]
]

{ #category : 'partitions' }
DsCollection >> partitionedByKey: anInteger [
	"In that many partitions. See #partitionedByKey."

	self checkPartitionCount: anInteger.
	^ self class pool: pool node: (node cutBy: (DsCut partitions: anInteger))
]

{ #category : 'partitions' }
DsCollection >> partitionedByKey: aBlock into: anInteger [
	"The block gets a key and answers an integer: pairs whose keys have the same number, modulo the count of partitions, come together. It must answer the same number for equal keys, always. Two collections are cut in the same way when the block and the count are the same: give the same block to both. See #partitionedByKey."

	self checkPartitionCount: anInteger.
	^ self class pool: pool node: (node cutBy: (DsBlockCut partitions: anInteger block: aBlock))
]

{ #category : 'private' }
DsCollection >> partitionsAfter: nodes [
	"An exchange has as many partitions as what comes before it: when that was cut because it is large, it is still large."

	^ nodes inject: 1 into: [ :most :each | most max: each partitionCount ]
]

{ #category : 'accessing' }
DsCollection >> plan [
	"Answer a text that says how I would be computed: the stages, and what each task of a stage does. Nothing is computed."

	^ (self jobFor: DsGather new) plan
]

{ #category : 'accessing' }
DsCollection >> pool [

	^ pool
]

{ #category : 'printing' }
DsCollection >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		nextPutAll: node label;
		nextPut: $)
]

{ #category : 'computing' }
DsCollection >> reduce: aBlock [
	"Make one value of all my elements, two at a time. The partitions do it each on its own: the order of the elements must not matter, nor which are taken first."

	^ self reduce: aBlock ifEmpty: [ CollectionIsEmpty signalWith: self ]
]

{ #category : 'computing' }
DsCollection >> reduce: aBlock ifEmpty: anotherBlock [

	| values |
	values := (self jobFor: (DsFold block: aBlock)) run flatCollect: [ :each | each ].
	^ values ifEmpty: anotherBlock ifNotEmpty: [ values reduce: [ :a :b | aBlock value: a value: b ] ]
]

{ #category : 'by key' }
DsCollection >> reduceByKey: aBlock [
	"My elements are pairs. Answer one pair for each key, whose value the block made of all the values of the key, two at a time. The order must not matter."

	^ self exchange: 'reduceByKey: ' , aBlock distributedLabel combiner: (DsReducer block: aBlock)
]

{ #category : 'enumerating' }
DsCollection >> reject: aBlock [

	^ self with: ((DsSelectStep selector: #reject: block: aBlock)
			   wanted: false;
			   yourself)
]

{ #category : 'by key' }
DsCollection >> rightJoin: aCollection [
	"As #join:, with the pairs of the other collection that have no match too: key -> { nil. the other value }."

	^ self join: aCollection as: 'rightJoin:' reader: (DsJoinReader keepsLeft: false keepsRight: true)
]

{ #category : 'keeping' }
DsCollection >> saved [
	"Compute my elements now and write them to files of the pool. Answer a collection that reads them, and that does not know how they were made. So nothing is ever computed again, a lost worker loses nothing of it, and the collections before me can go.
	A program that makes each collection from the one before sends me from time to time: otherwise the history of the last one grows with each round, and one lost worker can make all of it run again.
	The files go with #drop, when nobody holds the collection any more, or with the pool."

	| saved isComplete |
	isComplete := false.
	DsUndisturbed
		evaluate: [
				saved := DsSaved pool: pool label: node label.
				pool addKept: saved. "Before its files: the pool removes those of collections that it does not know"
				(self jobFor: DsSaveOutput new) saveIn: saved.
				isComplete := true ]
		thenAlways: [ (isComplete or: [ saved isNil ]) ifFalse: [ saved drop ] ].
	^ self class pool: pool node: (DsSavedNode saved: saved cut: (node hasCurrentCut ifTrue: [ node cut ]))
]

{ #category : 'enumerating' }
DsCollection >> select: aBlock [

	^ self with: ((DsSelectStep selector: #select: block: aBlock)
			   wanted: true;
			   yourself)
]

{ #category : 'initialization' }
DsCollection >> setPool: aPool node: aNode [

	pool := aPool.
	node := aNode
]

{ #category : 'accessing' }
DsCollection >> size [
	"Compute my elements and count them."

	^ self inject: 0 into: [ :count :each | count + 1 ] combine: [ :a :b | a + b ]
]

{ #category : 'sorting' }
DsCollection >> sorted [
	"Answer my elements in the order of #<=."

	^ self sorted: nil
]

{ #category : 'sorting' }
DsCollection >> sorted: aSortFunction [
	"A block of two arguments that answers whether the first one comes before the second one, or what #ascending and #descending answer: #name ascending."

	| order |
	order := DsOrder function: aSortFunction.
	^ self class pool: pool node: (DsRangeExchange
			   label: order label
			   inputs: { node }
			   output: (DsSortOutput order: order)
			   reader: (DsMergeReader order: order)
			   partitions: (self partitionsAfter: { node }))
]

{ #category : 'computing' }
DsCollection >> sum [

	^ self inject: 0 into: [ :sum :each | sum + each ] combine: [ :a :b | a + b ]
]

{ #category : 'computing' }
DsCollection >> sum: aBlock [

	^ (self collect: aBlock) sum
]

{ #category : 'by key' }
DsCollection >> values [

	^ self collect: [ :each | each value ]
]

{ #category : 'private' }
DsCollection >> with: aStep [

	^ self class pool: pool node: (DsStepNode input: node step: aStep)
]

{ #category : 'writing' }
DsCollection >> writeLinesTo: aDirectory [
	"Write each element as a line of text in UTF-8, in one file for each partition: part-00001.txt and so on, in their order. The directory must be new or empty. The files have these names when all of them are complete, and none is left when the job fails or is stopped."

	| directory names |
	directory := aDirectory asFileReference asAbsolute.
	(directory exists and: [ directory hasChildren ]) ifTrue: [ DsError signal: 'There is something in ' , directory fullName ].
	directory ensureCreateDirectory.
	DsUndisturbed
		evaluate: [
				names := (self jobFor: (DsLineOutput directory: directory distributedLocation)) run.
				DsUndisturbed value: [
						names doWithIndex: [ :each :index |
							DsSystem current insist: [ directory / each renameTo: ('part-{1}.txt' format: { (index printPaddedWith: $0 to: 5) }) ] ] ] ]
		thenAlways: [
		directory files do: [ :each | (each basename beginsWith: '_') ifTrue: [ DsSystem current insist: [ each ensureDelete ] ] ] ].
	^ directory
]
