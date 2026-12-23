"
I give all the elements of a partition to the block at once, in an OrderedCollection, and go on with the elements of the collection that it answers. The partition must fit in the memory of a worker.

	pool := DsPool workers: 2.
	((pool partition: (1 to: 10) into: 2) collectPartitions: [ :all | { all sum } ]) asArray
"
Class {
	#name : 'DsPartitionStep',
	#superclass : 'DsStep',
	#category : 'Distributed-Steps',
	#package : 'Distributed',
	#tag : 'Steps'
}

{ #category : 'operations' }
DsPartitionStep >> into: aBlock in: aRun [

	| all function |
	function := block.
	all := OrderedCollection new.
	aRun atEnd: [ (function value: all) do: aBlock ].
	^ [ :each | all addLast: each ]
]
