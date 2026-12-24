"
I spread pairs by what a block of the user answers for the key, an integer, modulo the number of partitions.

	DsBlockCut partitions: 8 block: [ :key | key // 1000 ]

Nobody can say whether two blocks do the same, so two of us are equal when they have the same block: the same object, or the same selector.
"
Class {
	#name : 'DsBlockCut',
	#superclass : 'DsCut',
	#instVars : [
		'block',
		'function'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'instance creation' }
DsBlockCut class >> partitions: anInteger block: aBlockOrSelector [

	^ (self partitions: anInteger)
		  setBlock: aBlockOrSelector;
		  yourself
]

{ #category : 'comparing' }
DsBlockCut >> = anObject [

	^ super = anObject and: [ block = anObject block ]
]

{ #category : 'accessing' }
DsBlockCut >> block [

	^ block
]

{ #category : 'comparing' }
DsBlockCut >> hash [

	^ super hash bitXor: block hash
]

{ #category : 'accessing' }
DsBlockCut >> label [

	^ 'by key: ' , block distributedLabel
]

{ #category : 'accessing' }
DsBlockCut >> output [

	^ DsBlockOutput partitions: count function: function usesKey: true
]

{ #category : 'initialization' }
DsBlockCut >> setBlock: aBlockOrSelector [

	block := aBlockOrSelector.
	function := aBlockOrSelector distributedFunction
]
