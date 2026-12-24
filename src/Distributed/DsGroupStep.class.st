"
I combine the values of each key when all the pairs of the key are in one partition already. That is an exchange without its two halves: nothing is written or moved, unless the memory gets short.

	DsGroupStep label: 'groupByKey' combiner: DsGrouper new
"
Class {
	#name : 'DsGroupStep',
	#superclass : 'DsStep',
	#instVars : [
		'label',
		'combiner'
	],
	#category : 'Distributed-Steps',
	#package : 'Distributed',
	#tag : 'Steps'
}

{ #category : 'instance creation' }
DsGroupStep class >> label: aString combiner: aCombiner [

	^ self new
		  setLabel: aString combiner: aCombiner;
		  yourself
]

{ #category : 'operations' }
DsGroupStep >> into: aBlock in: aRun [

	| states reader writer count |
	states := DsStates combiner: combiner.
	reader := DsGroupReader combiner: combiner.
	writer := nil.
	count := 0.
	aRun atEnd: [
			writer ifNil: [ states do: aBlock ] ifNotNil: [
					states writeTo: writer.
					reader
						readAllOf: writer
						level: 2
						in: aRun
						into: aBlock ].
			states := nil ].
	^ [ :each |
		  states add: each.
		  count := count + 1.
		  ((count bitAnd: 255) = 0 and: [ states size > 1 and: [ aRun isMemoryShort ] ]) ifTrue: [
				  writer ifNil: [ writer := DsHashWriter in: aRun partitions: reader smallerPartitions level: 1 ].
				  states writeTo: writer ] ]
]

{ #category : 'testing' }
DsGroupStep >> keepsKeys [

	^ true
]

{ #category : 'accessing' }
DsGroupStep >> label [

	^ label , ', nothing moves'
]

{ #category : 'testing' }
DsGroupStep >> needsCut [

	^ true
]

{ #category : 'initialization' }
DsGroupStep >> setLabel: aString combiner: aCombiner [

	label := aString.
	combiner := aCombiner
]
